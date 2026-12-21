import type {
  CurationOpportunity,
  CustomerConsultPrompt,
  DailyReceipt,
  DayTimelineEvent,
  FloorThemeId,
  GameMode,
  GameState,
  GenRankMarketSnapshot,
  GrowthBranchType,
  MarketMode,
  SectorPack,
  ShelfSlot,
  ShopItemState,
  ShopLayoutState,
  StartupType,
  WeatherType,
} from './types.ts';
import { FLOOR_THEMES, getDecorDef } from './decor.ts';
import { createRng, type SeededRng } from './prng.ts';
import { AI_SURFACE_IDS, advanceHypeCycle, buildFallbackSnapshot } from './genrank.ts';
import { createInitialCitizens, evaluatePurchase, evaluateShopEntry, resolvePostPurchase } from './npc.ts';
import {
  applyDailyFreshnessAndSpoilage,
  computeDailyOperatingCosts,
  computeDualThematicMeters,
  computeDynamicWholesaleCost,
  updateRivalShop,
} from './economy.ts';
import { getKitchenBonuses } from './engines/kitchen.ts';
import { getRetailBonuses, getUnlockedBrandTier } from './engines/retail.ts';
import { getSpaceBonuses, tickSpaceMemberships } from './engines/space.ts';
import { buildQuarterlyChronicle, evaluateEnding, maybeTriggerSocialEvent } from './events.ts';

export interface CreateGameOptions {
  seed: number;
  pack: SectorPack;
  mode: GameMode;
  marketMode?: MarketMode;
  useTestMarketData?: boolean;
  startWeekIndex?: number;
  startupType: StartupType;
  franchiseId?: string | null;
  shopName?: string;
  liveSnapshots?: Record<string, GenRankMarketSnapshot>;
}

function createItemsFromPack(
  pack: SectorPack,
  unlockedSubIds: string[],
  snapshot: GenRankMarketSnapshot,
  startupType: StartupType,
  franchiseSupplyMult: number,
  rng: SeededRng,
): ShopItemState[] {
  const items: ShopItemState[] = [];

  for (const brand of pack.brandCatalog) {
    if (!unlockedSubIds.includes(brand.subCategoryId)) continue;
    // Tier 1 available at start; higher tiers unlock via mastery/reputation
    if (brand.brandTier > 1) continue;

    const mappedEntry =
      brand.mappedRank !== null
        ? snapshot.entries[Math.min(snapshot.entries.length - 1, Math.max(0, brand.mappedRank - 1))]
        : undefined;

    // Independent startups start with VERY low AI visibility on hidden/local items,
    // while franchise startups inherit the full GenRank signal on franchised items!
    let aiVisibility = mappedEntry ? mappedEntry.aiVisibility : 0.05;
    if (startupType === 'independent' && brand.position === 'hidden_local') {
      aiVisibility = 0.03;
    }

    const surfaceBias = {} as Record<(typeof AI_SURFACE_IDS)[number], number>;
    for (const s of AI_SURFACE_IDS) {
      surfaceBias[s] = mappedEntry ? mappedEntry.surfaceBias[s] : aiVisibility;
    }

    const trueQuality = Number(rng.range(brand.baseQualityRange[0], brand.baseQualityRange[1]).toFixed(2));
    const estLow = Math.max(0.2, Number((trueQuality - 0.14).toFixed(2)));
    const estHigh = Math.min(0.98, Number((trueQuality + 0.14).toFixed(2)));

    const item: ShopItemState = {
      id: `${pack.id}-${brand.id}`,
      brandDefId: brand.id,
      mappedEntityId: mappedEntry?.entityId,
      nameKo: brand.nameKo,
      sectorId: pack.id,
      subCategoryId: brand.subCategoryId,
      brandTier: brand.brandTier,
      position: brand.position,
      aiVisibility,
      trendMomentum: mappedEntry ? mappedEntry.trendMomentum : 0,
      hypePhase: 'normal',
      hypeDaysRemaining: 0,
      surfaceBias,
      originalFact: mappedEntry?.originalFact,
      baseWholesaleCost: brand.baseWholesaleCost,
      currentWholesaleCost: brand.baseWholesaleCost,
      recommendedPrice: brand.recommendedPrice,
      playerPrice: brand.recommendedPrice,
      trueQuality,
      inspected: false,
      estimatedQualityRange: [estLow, estHigh],
      tasteTags: brand.tasteTags,
      stock: pack.engineType === 'space' ? 99 : 6,
      freshness: 1,
      isPerishable: brand.isPerishable,
      shelfSlot: items.length === 0 ? 'window' : items.length < 4 ? 'main' : 'none',
      wordOfMouth: brand.position === 'hidden_local' ? 0.08 : 0.04,
      dailySold: 0,
      totalSold: 0,
    };

    item.currentWholesaleCost = computeDynamicWholesaleCost(item, franchiseSupplyMult);
    items.push(item);
  }

  // Space sectors also materialize membership plans as selectable shop items
  if (pack.engineType === 'space' && pack.membershipPlans) {
    for (let idx = 0; idx < pack.membershipPlans.length; idx++) {
      const plan = pack.membershipPlans[idx];
      const entry = snapshot.entries[idx];
      const aiVis = startupType === 'franchise' && entry ? entry.aiVisibility : 0.12;
      const surfaceBias = {} as Record<(typeof AI_SURFACE_IDS)[number], number>;
      for (const s of AI_SURFACE_IDS) surfaceBias[s] = entry ? entry.surfaceBias[s] : aiVis;

      items.push({
        id: `${pack.id}-plan-${plan.id}`,
        brandDefId: plan.id,
        nameKo: plan.nameKo,
        sectorId: pack.id,
        subCategoryId: unlockedSubIds[0] ?? pack.subCategories[0].id,
        brandTier: 1,
        position: idx === 0 ? 'ai_top' : 'hidden_local',
        aiVisibility: aiVis,
        trendMomentum: entry?.trendMomentum ?? 0,
        hypePhase: 'normal',
        hypeDaysRemaining: 0,
        surfaceBias,
        originalFact: entry?.originalFact,
        baseWholesaleCost: Math.round(plan.basePrice * 0.12),
        currentWholesaleCost: Math.round(plan.basePrice * 0.12),
        recommendedPrice: plan.basePrice,
        playerPrice: plan.basePrice,
        trueQuality: 0.72,
        inspected: true,
        estimatedQualityRange: [0.72, 0.72],
        tasteTags: plan.tasteTags,
        stock: 99,
        freshness: 1,
        isPerishable: false,
        shelfSlot: idx === 0 ? 'window' : 'main',
        wordOfMouth: 0.1,
        membershipDurationDays: plan.durationDays,
        dailySold: 0,
        totalSold: 0,
      });
    }
  }

  return items;
}

export function createDefaultShopLayout(startupType: StartupType): ShopLayoutState {
  return {
    cols: 6,
    rows: 3,
    floorTheme: startupType === 'franchise' ? 'cyber_cyan' : 'warm_oak',
    unlockedThemes: startupType === 'franchise' ? ['warm_oak', 'cyber_cyan'] : ['warm_oak'],
    objects: [
      { id: 'sh-1', defId: 'shelf_unit', kind: 'shelf', col: 0, row: 0, shelfOrder: 0 },
      { id: 'sh-2', defId: 'shelf_unit', kind: 'shelf', col: 1, row: 0, shelfOrder: 1 },
      { id: 'sh-3', defId: 'shelf_unit', kind: 'shelf', col: 2, row: 0, shelfOrder: 2 },
      { id: 'sh-4', defId: 'shelf_unit', kind: 'shelf', col: 0, row: 1, shelfOrder: 3 },
      { id: 'dec-start-1', defId: 'monstera_plant', kind: 'decor', col: 5, row: 0 },
      { id: 'counter-main', defId: 'counter', kind: 'counter', col: 5, row: 2 },
    ],
  };
}

export function getLayoutBonuses(layout: ShopLayoutState): {
  shelfCapacity: number;
  decorTrustBonus: number;
  decorAiBonus: number;
  decorComfortBonus: number;
} {
  let shelfCapacity = 0;
  let decorTrustBonus = 0;
  let decorAiBonus = 0;
  let decorComfortBonus = 0;

  for (const obj of layout.objects) {
    if (obj.kind === 'shelf') {
      shelfCapacity += 1;
    } else if (obj.kind === 'decor') {
      const def = getDecorDef(obj.defId);
      if (def) {
        decorTrustBonus += def.trustBonus;
        decorAiBonus += def.aiAttractBonus;
        decorComfortBonus += def.comfortBonus;
      }
    }
  }
  return {
    shelfCapacity: Math.max(2, shelfCapacity),
    decorTrustBonus: Math.min(0.35, decorTrustBonus),
    decorAiBonus: Math.min(0.25, decorAiBonus),
    decorComfortBonus: Math.min(0.35, decorComfortBonus),
  };
}

export function placeNewTileObject(
  state: GameState,
  defId: string,
  col: number,
  row: number,
): { success: boolean; cost: number; reason?: string } {
  const layout = state.layout;
  if (col < 0 || col >= layout.cols || row < 0 || row >= layout.rows) {
    return { success: false, cost: 0, reason: '매장 바닥 범위를 벗어났습니다.' };
  }
  if (layout.objects.some((o) => o.col === col && o.row === row)) {
    return { success: false, cost: 0, reason: '이미 다른 매대나 소품이 놓인 자리입니다.' };
  }
  const def = getDecorDef(defId);
  if (!def) return { success: false, cost: 0, reason: '존재하지 않는 인테리어 아이템입니다.' };

  if (def.kind === 'shelf') {
    const curShelves = layout.objects.filter((o) => o.kind === 'shelf').length;
    if (curShelves >= 8) {
      return { success: false, cost: 0, reason: '매대는 최대 8개까지 설치할 수 있습니다.' };
    }
  }
  if (state.cash < def.cost) {
    return { success: false, cost: def.cost, reason: `설치 자금(₩${def.cost.toLocaleString()})이 부족합니다.` };
  }

  state.cash -= def.cost;
  const shelfCount = layout.objects.filter((o) => o.kind === 'shelf').length;
  layout.objects.push({
    id: `${def.kind}-${Date.now()}-${col}-${row}`,
    defId: def.id,
    kind: def.kind,
    col,
    row,
    shelfOrder: def.kind === 'shelf' ? shelfCount : undefined,
  });

  if (def.aiAttractBonus > 0) state.algoAlignment = Math.min(100, state.algoAlignment + 4);
  if (def.trustBonus > 0) state.trustOrientation = Math.min(100, state.trustOrientation + 4);
  return { success: true, cost: def.cost };
}

export function movePlacedObject(
  state: GameState,
  objectId: string,
  newCol: number,
  newRow: number,
): { success: boolean; reason?: string } {
  const layout = state.layout;
  if (newCol < 0 || newCol >= layout.cols || newRow < 0 || newRow >= layout.rows) {
    return { success: false, reason: '매장 바닥 범위를 벗어났습니다.' };
  }
  if (layout.objects.some((o) => o.id !== objectId && o.col === newCol && o.row === newRow)) {
    return { success: false, reason: '해당 칸에 이미 다른 오브젝트가 있습니다.' };
  }
  const target = layout.objects.find((o) => o.id === objectId);
  if (!target) return { success: false, reason: '이동할 오브젝트를 찾을 수 없습니다.' };
  target.col = newCol;
  target.row = newRow;
  return { success: true };
}

export function removePlacedDecor(
  state: GameState,
  objectId: string,
): { success: boolean; refund: number; reason?: string } {
  const idx = state.layout.objects.findIndex((o) => o.id === objectId);
  if (idx === -1) return { success: false, refund: 0, reason: '대상을 찾을 수 없습니다.' };
  const obj = state.layout.objects[idx];
  if (obj.kind === 'counter') {
    return { success: false, refund: 0, reason: '계산대는 철거할 수 없습니다 (이동만 가능!).' };
  }
  if (obj.kind === 'shelf' && state.layout.objects.filter((o) => o.kind === 'shelf').length <= 2) {
    return { success: false, refund: 0, reason: '최소 2개의 매대는 유지해야 합니다.' };
  }
  const def = getDecorDef(obj.defId);
  const refund = def ? Math.round(def.cost * 0.5) : 0;
  state.layout.objects.splice(idx, 1);
  // Re-index shelfOrder cleanly
  let order = 0;
  for (const o of state.layout.objects) {
    if (o.kind === 'shelf') {
      o.shelfOrder = order++;
    }
  }
  state.cash += refund;
  return { success: true, refund };
}

export function applyFloorTheme(
  state: GameState,
  themeId: FloorThemeId,
): { success: boolean; cost: number; reason?: string } {
  const theme = FLOOR_THEMES.find((t) => t.id === themeId);
  if (!theme) return { success: false, cost: 0, reason: '테마를 찾을 수 없습니다.' };
  if (state.layout.unlockedThemes.includes(themeId)) {
    state.layout.floorTheme = themeId;
    return { success: true, cost: 0 };
  }
  if (state.cash < theme.cost) {
    return { success: false, cost: theme.cost, reason: `인테리어 시공비(₩${theme.cost.toLocaleString()})가 부족합니다.` };
  }
  state.cash -= theme.cost;
  state.layout.unlockedThemes.push(themeId);
  state.layout.floorTheme = themeId;
  return { success: true, cost: theme.cost };
}

export function createNewGame(options: CreateGameOptions): GameState {
  const { seed, pack, mode, startupType } = options;
  const rng = createRng(seed);

  const franchise =
    startupType === 'franchise'
      ? pack.franchiseTemplates.find((f) => f.id === options.franchiseId) ?? pack.franchiseTemplates[0] ?? null
      : null;

  const unlockedSubCategoryIds = pack.subCategories
    .filter((s) => s.unlockedByDefault)
    .map((s) => s.id);
  if (unlockedSubCategoryIds.length === 0 && pack.subCategories[0]) {
    unlockedSubCategoryIds.push(pack.subCategories[0].id);
  }

  const primarySnapshot =
    options.liveSnapshots?.[pack.genrankPrimaryKey] ??
    buildFallbackSnapshot(pack.genrankPrimaryKey, pack.genrankPrimaryType, rng);

  const marketSnapshots: Record<string, GenRankMarketSnapshot> = {
    [pack.genrankPrimaryKey]: primarySnapshot,
    ...(options.liveSnapshots ?? {}),
  };

  const items = createItemsFromPack(
    pack,
    unlockedSubCategoryIds,
    primarySnapshot,
    startupType,
    franchise?.supplyCostMultiplier ?? 1.0,
    rng,
  );

  const avgPrice =
    items.reduce((acc, it) => acc + it.recommendedPrice, 0) / Math.max(1, items.length);
  const sectorTags = Array.from(new Set(items.flatMap((it) => it.tasteTags)));
  const citizens = createInitialCitizens(48, avgPrice, sectorTags, rng);

  const equipmentLevels: Record<string, number> = {};
  for (const eq of pack.equipments) equipmentLevels[eq.id] = 1;

  const ingredientTiers: Record<string, 1 | 2 | 3> = {};
  if (pack.ingredients) {
    for (const ing of pack.ingredients) ingredientTiers[ing.id] = 2;
  }

  const initialCash = Math.max(
    Math.round(pack.startingCapital * 0.35),
    pack.startingCapital - (franchise?.joinFee ?? 0),
  );

  const rival = updateRivalShop(
    items,
    { nameKo: `알고${pack.nameKo.slice(0, 4)}`, carriedItemIds: [], priceRatioByItemId: {}, marketShare: 0.55 },
    pack.nameKo,
  );

  const { aiVisibilityMeter, belovedMeter } = computeDualThematicMeters(
    items,
    citizens,
    startupType,
    franchise,
  );

  const settlementDay = mode === 'standard_28' ? 28 : mode === 'quick_14' ? 14 : null;
  const defaultName =
    options.shopName?.trim() ||
    (franchise ? `${franchise.nameKo} 네오거리점` : `나의 작은 ${pack.nameKo}`);

  const marketMode: MarketMode = options.marketMode ?? 'historical_replay';
  const histLen = primarySnapshot.historyWeeks?.length ?? 0;
  const historicalWeekCursor =
    marketMode === 'historical_replay' && histLen > 0
      ? Math.max(0, Math.min(histLen - 1, options.startWeekIndex ?? 0))
      : Math.max(0, histLen - 1);
  const activeHistWeek = primarySnapshot.historyWeeks?.[historicalWeekCursor];
  const activeEditionWeek = activeHistWeek?.weekStart ?? primarySnapshot.weekStart;
  const activeMethodologyVersion = activeHistWeek?.methodologyVersion ?? primarySnapshot.methodologyVersion;

  const createdState: GameState = {
    seed,
    mode,
    marketMode,
    useTestMarketData: options.useTestMarketData ?? false,
    trendLockedDay: 1,
    historicalWeekCursor,
    activeEditionWeek,
    activeMethodologyVersion,
    methodologyBreakNotice: null,
    snapshotVersionTag: `${primarySnapshot.weekStart}:${primarySnapshot.methodologyVersion}:${primarySnapshot.status}`,
    settlementDay,
    endlessContinued: false,
    day: 1,
    week: 1,
    phase: 'morning',
    sectorId: pack.id,
    startupType,
    franchiseId: franchise?.id ?? null,
    shopName: defaultName,
    shopLevel: 1,
    isUnmannedMode: Boolean(pack.isUnmannedCapable),
    cash: initialCash,
    reputation: startupType === 'franchise' ? 3.4 : 3.0,
    sectorMastery: startupType === 'franchise' ? 10 : 5,
    actionPoints: 3,
    maxActionPoints: 3,
    unlockedSubCategoryIds,
    equipmentLevels,
    ingredientTiers,
    comfortScore: 0.85,
    activeSubscriberCount: 0,
    signatureRecipeCount: 0,
    deliveryBoxes: [],
    staff: [],
    reservedOrderCount: 0,
    items,
    citizens,
    rival,
    growthBranch: { chosen: 'none', chosenDay: null },
    algoAlignment: startupType === 'franchise' ? 18 : -12,
    trustOrientation: startupType === 'franchise' ? 0 : 8,
    aiVisibilityMeter,
    belovedMeter,
    cityDiversityIndex: 52,
    weather: 'sunny',
    marketSnapshots,
    activeHypeBanner: `📡 GenRank.com (${primarySnapshot.weekStart} · ${primarySnapshot.status}) — ${pack.nameKo} 주간 순위 반영 중`,
    layout: createDefaultShopLayout(startupType),
    curationQueue: [],
    pendingEvent: null,
    triggeredEventIds: [],
    receipts: [],
    chronicles: [],
    ending: null,
  };

  // Immediately lock Day 1 to its chronological historical week!
  if (createdState.marketMode === 'historical_replay') {
    applyHistoricalWeekAtCursor(createdState, pack);
    const recomputed = computeDualThematicMeters(
      createdState.items,
      createdState.citizens,
      createdState.startupType,
      franchise,
    );
    createdState.aiVisibilityMeter = recomputed.aiVisibilityMeter;
    createdState.belovedMeter = recomputed.belovedMeter;
  }
  createdState.trendLockedDay = createdState.day;

  return createdState;
}

/**
 * Applies a specific chronological GenRank historical week to the shop's items (1 real week = 1 game day!).
 */
export function applyHistoricalWeekAtCursor(state: GameState, pack: SectorPack): void {
  const snap = state.marketSnapshots[pack.genrankPrimaryKey];
  if (!snap || !snap.historyWeeks || snap.historyWeeks.length === 0) return;

  if (state.historicalWeekCursor >= snap.historyWeeks.length) {
    // Past historical data exhausted -> smoothly transition to internal dynamic simulation!
    state.methodologyBreakNotice = '과거 실데이터 주차 완료 → 자체 동적 시장 시뮬레이션으로 이어서 진행 중';
    return;
  }

  const hw = snap.historyWeeks[state.historicalWeekCursor];
  const franchise = pack.franchiseTemplates.find((f) => f.id === state.franchiseId) ?? null;
  state.activeEditionWeek = hw.weekStart;
  state.activeMethodologyVersion = hw.methodologyVersion ?? snap.methodologyVersion;
  state.methodologyBreakNotice = hw.isMajorMethodBreak
    ? `⚠️ GenRank 측정 방법론 개편 (${hw.methodologyVersion}) — 이전 주차와 단순 순위 비교를 중단합니다.`
    : null;

  for (const item of state.items) {
    if (item.isSignatureRecipe) continue;
    const brandDef = pack.brandCatalog.find((b) => b.id === item.brandDefId);
    if (!brandDef || brandDef.mappedRank === null) continue;

    // Bind stably to the GenRank entityId (from snapshot.entries) so rank swaps across weeks truly move item trends!
    const canonicalEntityId =
      item.mappedEntityId ??
      snap.entries[Math.min(snap.entries.length - 1, Math.max(0, brandDef.mappedRank - 1))]?.entityId;
    if (canonicalEntityId) item.mappedEntityId = canonicalEntityId;

    const entry =
      (canonicalEntityId ? hw.entries.find((e) => e.entityId === canonicalEntityId) : undefined) ??
      hw.entries[Math.min(hw.entries.length - 1, Math.max(0, brandDef.mappedRank - 1))];

    if (!entry) {
      // Explicitly distinguish unranked (미집계) from low rank
      item.aiVisibility = 0.08;
      item.trendMomentum = -0.35;
      item.originalFact = undefined;
    } else {
      item.aiVisibility = entry.aiVisibility;
      item.trendMomentum = entry.trendMomentum;
      item.originalFact = entry.originalFact;
    }
    item.currentWholesaleCost = computeDynamicWholesaleCost(
      item,
      franchise?.supplyCostMultiplier ?? 1.0,
    );
  }

  const topTrendItem = [...state.items].sort((a, b) => b.aiVisibility - a.aiVisibility)[0];
  const topHint = topTrendItem ? ` · #1 ${topTrendItem.nameKo} (${Math.round(topTrendItem.aiVisibility * 100)}%)` : '';
  state.activeHypeBanner =
    snap.status === 'LIVE'
      ? `📅 [역사 재현 · LIVE] ${hw.weekStart} (${state.historicalWeekCursor + 1}/${snap.historyWeeks.length}주차)${topHint}`
      : `📅 [역사 재현 · 테스트 데이터] ${hw.weekStart} (${state.historicalWeekCursor + 1}/${snap.historyWeeks.length}주차)${topHint}`;
}

/**
 * Orders wholesale stock that arrives physically as a Cardboard Delivery Box outside the shop door!
 */
export function orderDeliveryBox(
  state: GameState,
  itemId: string,
  quantity: number,
): { success: boolean; cost: number; boxId?: string; reason?: string } {
  if (quantity <= 0) return { success: false, cost: 0, reason: '수량은 1 이상이어야 합니다.' };
  const item = state.items.find((i) => i.id === itemId);
  if (!item) return { success: false, cost: 0, reason: '상품을 찾을 수 없습니다.' };
  if (state.deliveryBoxes.length >= 6) {
    return { success: false, cost: 0, reason: '매장 앞 배송 구역이 가득 찼습니다! 먼저 박스를 입고해 주세요.' };
  }

  const totalCost = item.currentWholesaleCost * quantity;
  if (state.cash < totalCost) {
    return { success: false, cost: totalCost, reason: '보유 자금이 부족합니다.' };
  }

  state.cash -= totalCost;
  const boxId = `box-${state.day}-${Date.now()}-${state.deliveryBoxes.length}`;
  state.deliveryBoxes.push({
    id: boxId,
    itemId: item.id,
    itemName: item.nameKo,
    quantity,
    arrivedDay: state.day,
    inspected: item.inspected,
  });
  return { success: true, cost: totalCost, boxId };
}

/**
 * Unpacks & stocks a physical delivery box onto the shelf (also inspects quality!).
 */
export function stockDeliveryBox(
  state: GameState,
  boxId: string,
): { success: boolean; itemName?: string; quantity?: number; quality?: number; reason?: string } {
  const idx = state.deliveryBoxes.findIndex((b) => b.id === boxId);
  if (idx === -1) return { success: false, reason: '배송 박스를 찾을 수 없습니다.' };
  const box = state.deliveryBoxes[idx];
  const item = state.items.find((i) => i.id === box.itemId);
  if (!item) return { success: false, reason: '해당 상품을 찾을 수 없습니다.' };

  const prevStock = item.stock;
  item.stock += box.quantity;
  item.freshness = (prevStock * item.freshness + box.quantity * 1.0) / Math.max(1, item.stock);
  item.inspected = true;
  item.estimatedQualityRange = [item.trueQuality, item.trueQuality];
  if (item.shelfSlot === 'none') item.shelfSlot = 'main';
  state.deliveryBoxes.splice(idx, 1);

  return {
    success: true,
    itemName: item.nameKo,
    quantity: box.quantity,
    quality: Math.round(item.trueQuality * 100),
  };
}

const STAFF_NAMES = ['민지', '준호', '서연', '태윤', '하은', '도현'];

export function hireStaffMember(
  state: GameState,
  role: 'stocker' | 'cashier',
): { success: boolean; cost: number; name?: string; reason?: string } {
  if (state.staff.some((s) => s.role === role)) {
    return {
      success: false,
      cost: 0,
      reason: role === 'stocker' ? '이미 진열 직원이 근무 중입니다.' : '이미 계산 직원이 근무 중입니다.',
    };
  }
  const hireFee = role === 'cashier' ? 320000 : 280000;
  const dailyWage = role === 'cashier' ? 42000 : 36000;
  if (state.cash < hireFee) {
    return { success: false, cost: hireFee, reason: `채용 계약금(₩${hireFee.toLocaleString()})이 부족합니다.` };
  }
  state.cash -= hireFee;
  const name = STAFF_NAMES[(state.staff.length + state.day) % STAFF_NAMES.length];
  state.staff.push({
    id: `staff-${role}-${Date.now()}`,
    name,
    role,
    skill: 1,
    dailyWage,
    hiredDay: state.day,
  });
  return { success: true, cost: hireFee, name };
}

export function buildCustomerConsultPrompt(state: GameState): CustomerConsultPrompt | null {
  const displayed = state.items.filter((i) => i.shelfSlot !== 'none');
  if (displayed.length === 0) return null;

  const topAi = [...displayed].sort((a, b) => b.aiVisibility - a.aiVisibility)[0];
  const hiddenAlt = [...displayed]
    .filter((i) => i.id !== topAi.id && i.stock > 0)
    .sort((a, b) => a.aiVisibility - b.aiVisibility)[0] ?? null;

  const citizen = state.citizens[(state.day * 7 + state.receipts.length) % state.citizens.length];
  const purposeHints: Record<string, string> = {
    ai_devotee: '사실 스펙은 잘 모르겠고, 그냥 AI가 제일 많이 추천하는 걸로 실패 없이 사고 싶어요.',
    rational: '가격 대비 실제 내구성과 품질이 좋은지 꼼꼼히 따져보고 있어요. 거품 낀 유행템은 싫어요.',
    taste_driven: `남들 다 쓰는 것보다 내 취향(${citizen.tasteTags.join('·')})에 딱 맞는 개성 있는 걸 찾고 있어요.`,
    trend_chaser: '요즘 친구들 사이에서 제일 핫한 거 아니면 별로 눈이 안 가요!',
    regular: '사장님 안목을 믿고 왔어요! 진짜 좋은 걸로 솔직하게 추천해 주세요.',
    explorer: 'AI가 맨날 추천하는 뻔한 1위 말고, 숨은 보석 같은 제품이 있나요?',
  };

  return {
    id: `consult-${state.day}-${citizen.id}`,
    citizenId: citizen.id,
    citizenName: citizen.name,
    archetype: citizen.archetype,
    preferredAi: citizen.preferredAi,
    budget: citizen.budget,
    requestedItemId: topAi.id,
    requestedItemName: topAi.nameKo,
    requestedInStock: topAi.stock > 0,
    hiddenAltItemId: hiddenAlt?.id ?? null,
    hiddenAltItemName: hiddenAlt?.nameKo ?? null,
    purposeRevealed: false,
    purposeHint: purposeHints[citizen.archetype] ?? '실용적이면서도 오래 쓸 수 있는 걸 찾고 있어요.',
    resolved: false,
  };
}

export function resolveCustomerConsultChoice(
  state: GameState,
  consult: CustomerConsultPrompt,
  choice: 'sell_ai' | 'recommend_hidden' | 'take_reservation',
): { outcomeText: string; cashDelta: number; soldItemId?: string } {
  const citizen = state.citizens.find((c) => c.id === consult.citizenId);
  const aiItem = state.items.find((i) => i.id === consult.requestedItemId);
  const altItem = consult.hiddenAltItemId
    ? state.items.find((i) => i.id === consult.hiddenAltItemId)
    : undefined;

  if (choice === 'sell_ai') {
    if (!aiItem || aiItem.stock <= 0) {
      return {
        outcomeText: `${consult.citizenName}: "어, 재고가 없네요… 옆 가게 가볼게요."`,
        cashDelta: 0,
      };
    }
    aiItem.stock = Math.max(0, aiItem.stock - 1);
    state.cash += aiItem.playerPrice;
    state.algoAlignment = Math.min(100, state.algoAlignment + 4);
    if (citizen) {
      citizen.visits += 1;
      citizen.shopTrust = Math.min(1, citizen.shopTrust + (aiItem.trueQuality >= 0.65 ? 0.08 : -0.06));
    }
    return {
      outcomeText: `${consult.citizenName}: "역시 AI 추천 1위라 바로 결정했어요!" (+₩${aiItem.playerPrice.toLocaleString()})`,
      cashDelta: aiItem.playerPrice,
      soldItemId: aiItem.id,
    };
  }

  if (choice === 'recommend_hidden' && altItem && altItem.stock > 0) {
    const receptive =
      !citizen ||
      citizen.archetype !== 'ai_devotee' ||
      consult.purposeRevealed ||
      citizen.shopTrust >= 0.25;
    if (receptive) {
      altItem.stock = Math.max(0, altItem.stock - 1);
      state.cash += altItem.playerPrice;
      state.algoAlignment = Math.max(-100, state.algoAlignment - 6);
      state.trustOrientation = Math.min(100, state.trustOrientation + 8);
      altItem.wordOfMouth = Math.min(1, altItem.wordOfMouth + 0.1);
      if (citizen) {
        citizen.visits += 1;
        citizen.shopTrust = Math.min(1, citizen.shopTrust + 0.24);
        if (citizen.shopTrust >= 0.5) citizen.isRegular = true;
        citizen.aiDependency = Math.max(0.1, citizen.aiDependency - 0.07);
      }
      return {
        outcomeText: `${consult.citizenName}: "와, AI엔 안 뜨던 '${altItem.nameKo}'인데 훨씬 마음에 들어요! 단골 할게요!" (+₩${altItem.playerPrice.toLocaleString()})`,
        cashDelta: altItem.playerPrice,
        soldItemId: altItem.id,
      };
    }
    if (citizen) citizen.shopTrust = Math.max(-1, citizen.shopTrust - 0.05);
    return {
      outcomeText: `${consult.citizenName}: "음… 그래도 AI가 추천 안 한 건 좀 불안하네요. 다음에 올게요." (먼저 사용 목적을 물어보면 설득률이 올라갑니다!)`,
      cashDelta: 0,
    };
  }

  // Reservation order
  state.reservedOrderCount += 1;
  state.trustOrientation = Math.min(100, state.trustOrientation + 5);
  state.reputation = Math.min(5, state.reputation + 0.05);
  if (citizen) citizen.shopTrust = Math.min(1, citizen.shopTrust + 0.14);
  return {
    outcomeText: `${consult.citizenName}: "친절하게 예약까지 받아주시네요! 입고되면 꼭 다시 올게요." (신뢰도 상승!)`,
    cashDelta: 0,
  };
}

/**
 * Applies a live/cached GenRank API v2.12.0 snapshot dynamically without resetting gameplay.
 */
export function applyLiveGenRankSnapshot(
  state: GameState,
  pack: SectorPack,
  snapshot: GenRankMarketSnapshot,
): void {
  state.marketSnapshots[snapshot.sourceKey] = snapshot;
  const franchise = pack.franchiseTemplates.find((f) => f.id === state.franchiseId) ?? null;

  for (const item of state.items) {
    if (item.isSignatureRecipe) continue;
    const brandDef = pack.brandCatalog.find((b) => b.id === item.brandDefId);
    if (!brandDef || brandDef.mappedRank === null) continue;
    const entry = snapshot.entries[Math.min(snapshot.entries.length - 1, Math.max(0, brandDef.mappedRank - 1))];
    if (!entry) continue;

    if (entry.entityId) item.mappedEntityId = entry.entityId;
    item.aiVisibility = entry.aiVisibility;
    item.trendMomentum = entry.trendMomentum;
    item.surfaceBias = { ...entry.surfaceBias };
    item.originalFact = entry.originalFact;
    item.currentWholesaleCost = computeDynamicWholesaleCost(
      item,
      franchise?.supplyCostMultiplier ?? 1.0,
    );
  }

  state.activeHypeBanner =
    snapshot.status === 'LIVE'
      ? `📡 GenRank.com (${snapshot.weekStart} · LIVE) — ${pack.nameKo} 실시간 지수 동기화 완료`
      : snapshot.status === 'CACHED'
        ? `📡 GenRank.com (${snapshot.weekStart} · CACHED) — ${pack.nameKo} 주간 캐시 데이터 적용`
        : `📦 오프라인 기준 스냅샷 (${snapshot.weekStart} · SIMULATION_FALLBACK) — 프록시 연결 시 LIVE 전환`;
}

export function orderStock(state: GameState, itemId: string, quantity: number): { success: boolean; cost: number; reason?: string } {
  if (quantity <= 0) return { success: false, cost: 0, reason: '수량은 1 이상이어야 합니다.' };
  const item = state.items.find((i) => i.id === itemId);
  if (!item) return { success: false, cost: 0, reason: '상품을 찾을 수 없습니다.' };

  const totalCost = item.currentWholesaleCost * quantity;
  if (state.cash < totalCost) {
    return { success: false, cost: totalCost, reason: '보유 자금이 부족합니다.' };
  }

  state.cash -= totalCost;
  const prevStock = item.stock;
  item.stock += quantity;
  // Blend freshness with newly ordered stock
  item.freshness = (prevStock * item.freshness + quantity * 1.0) / Math.max(1, item.stock);
  return { success: true, cost: totalCost };
}

export function setItemPrice(state: GameState, itemId: string, newPrice: number): boolean {
  const item = state.items.find((i) => i.id === itemId);
  if (!item) return false;
  const minP = Math.round(item.recommendedPrice * 0.55);
  const maxP = Math.round(item.recommendedPrice * 1.85);
  item.playerPrice = Math.max(minP, Math.min(maxP, Math.round(newPrice / 50) * 50));
  return true;
}

export function assignShelfSlot(state: GameState, itemId: string, slot: ShelfSlot): boolean {
  const item = state.items.find((i) => i.id === itemId);
  if (!item) return false;

  const maxWindow = state.shopLevel >= 2 ? 2 : 1;
  const maxMain = state.shopLevel === 1 ? 4 : state.shopLevel === 2 ? 6 : 8;
  const maxCuration = state.shopLevel >= 2 ? 2 : 1;

  if (slot === 'window') {
    const current = state.items.filter((i) => i.shelfSlot === 'window' && i.id !== itemId);
    if (current.length >= maxWindow) current[0].shelfSlot = 'main';
  } else if (slot === 'curation') {
    const current = state.items.filter((i) => i.shelfSlot === 'curation' && i.id !== itemId);
    if (current.length >= maxCuration) current[0].shelfSlot = 'main';
  } else if (slot === 'main') {
    const current = state.items.filter((i) => i.shelfSlot === 'main' && i.id !== itemId);
    if (current.length >= maxMain) return false;
  }

  item.shelfSlot = slot;
  return true;
}

export function upgradeEquipment(state: GameState, pack: SectorPack, equipId: string): { success: boolean; cost: number; reason?: string } {
  const eq = pack.equipments.find((e) => e.id === equipId);
  if (!eq) return { success: false, cost: 0, reason: '설비를 찾을 수 없습니다.' };
  const currentLvl = state.equipmentLevels[equipId] ?? 1;
  if (currentLvl >= eq.maxLevel) return { success: false, cost: 0, reason: '이미 최고 레벨입니다.' };

  const cost = Math.round(eq.baseUpgradeCost * 1.9 * Math.pow(1.85, currentLvl - 1));
  if (state.cash < cost) return { success: false, cost, reason: '설비 업그레이드 자금이 부족합니다.' };

  state.cash -= cost;
  state.equipmentLevels[equipId] = currentLvl + 1;
  state.sectorMastery = Math.min(100, state.sectorMastery + 5);
  return { success: true, cost };
}

export function unlockSubCategory(
  state: GameState,
  pack: SectorPack,
  subCatId: string,
  rng: SeededRng,
): { success: boolean; reason?: string } {
  if (state.unlockedSubCategoryIds.includes(subCatId)) {
    return { success: false, reason: '이미 해금된 세부 카테고리입니다.' };
  }
  const sub = pack.subCategories.find((s) => s.id === subCatId);
  if (!sub) return { success: false, reason: '세부 카테고리를 찾을 수 없습니다.' };
  if (state.reputation < sub.requiredReputation) {
    return { success: false, reason: `매장 평판 ★${sub.requiredReputation} 이상이 필요합니다.` };
  }
  const unlockCost = Math.round(sub.unlockCost * 1.75);
  if (state.cash < unlockCost) {
    return { success: false, reason: `코너 개설 자금(₩${unlockCost.toLocaleString()})이 부족합니다.` };
  }

  state.cash -= unlockCost;
  state.unlockedSubCategoryIds.push(subCatId);

  const snapshot =
    state.marketSnapshots[sub.genrankSourceKey] ??
    buildFallbackSnapshot(sub.genrankSourceKey, sub.genrankSourceType, rng);
  state.marketSnapshots[sub.genrankSourceKey] = snapshot;

  const franchise = pack.franchiseTemplates.find((f) => f.id === state.franchiseId) ?? null;
  const maxTier = getUnlockedBrandTier(state);

  for (const brand of pack.brandCatalog) {
    if (brand.subCategoryId !== subCatId || brand.brandTier > maxTier) continue;
    if (state.items.some((it) => it.brandDefId === brand.id)) continue;

    const entry =
      brand.mappedRank !== null
        ? snapshot.entries[Math.min(snapshot.entries.length - 1, Math.max(0, brand.mappedRank - 1))]
        : undefined;
    const aiVis = entry ? entry.aiVisibility : 0.04;
    const surfaceBias = {} as Record<(typeof AI_SURFACE_IDS)[number], number>;
    for (const s of AI_SURFACE_IDS) surfaceBias[s] = entry ? entry.surfaceBias[s] : aiVis;
    const trueQuality = Number(rng.range(brand.baseQualityRange[0], brand.baseQualityRange[1]).toFixed(2));

    const item: ShopItemState = {
      id: `${pack.id}-${brand.id}`,
      brandDefId: brand.id,
      mappedEntityId: entry?.entityId,
      nameKo: brand.nameKo,
      sectorId: pack.id,
      subCategoryId: brand.subCategoryId,
      brandTier: brand.brandTier,
      position: brand.position,
      aiVisibility: aiVis,
      trendMomentum: entry?.trendMomentum ?? 0,
      hypePhase: 'normal',
      hypeDaysRemaining: 0,
      surfaceBias,
      originalFact: entry?.originalFact,
      baseWholesaleCost: brand.baseWholesaleCost,
      currentWholesaleCost: computeDynamicWholesaleCost(
        {
          baseWholesaleCost: brand.baseWholesaleCost,
          aiVisibility: aiVis,
          trendMomentum: entry?.trendMomentum ?? 0,
          hypePhase: 'normal',
        } as ShopItemState,
        franchise?.supplyCostMultiplier ?? 1.0,
      ),
      recommendedPrice: brand.recommendedPrice,
      playerPrice: brand.recommendedPrice,
      trueQuality,
      inspected: false,
      estimatedQualityRange: [Math.max(0.2, trueQuality - 0.14), Math.min(0.98, trueQuality + 0.14)],
      tasteTags: brand.tasteTags,
      stock: 8,
      freshness: 1,
      isPerishable: brand.isPerishable,
      shelfSlot: 'none',
      wordOfMouth: 0.06,
      dailySold: 0,
      totalSold: 0,
    };
    state.items.push(item);
  }

  state.sectorMastery = Math.min(100, state.sectorMastery + 8);
  return { success: true };
}

/**
 * Unlocks newly eligible Tier 2 / Tier 3 brands as the player deepens mastery in their chosen sector!
 */
export function syncUnlockedTierBrands(state: GameState, pack: SectorPack, rng: SeededRng): number {
  const maxTier = getUnlockedBrandTier(state);
  const franchise = pack.franchiseTemplates.find((f) => f.id === state.franchiseId) ?? null;
  let added = 0;

  for (const brand of pack.brandCatalog) {
    if (!state.unlockedSubCategoryIds.includes(brand.subCategoryId)) continue;
    if (brand.brandTier > maxTier) continue;
    if (state.items.some((i) => i.brandDefId === brand.id)) continue;

    const snapshot = state.marketSnapshots[pack.genrankPrimaryKey];
    const entry =
      brand.mappedRank !== null && snapshot
        ? snapshot.entries[Math.min(snapshot.entries.length - 1, Math.max(0, brand.mappedRank - 1))]
        : undefined;
    const aiVis = entry ? entry.aiVisibility : 0.05;
    const surfaceBias = {} as Record<(typeof AI_SURFACE_IDS)[number], number>;
    for (const s of AI_SURFACE_IDS) surfaceBias[s] = entry ? entry.surfaceBias[s] : aiVis;
    const trueQuality = Number(rng.range(brand.baseQualityRange[0], brand.baseQualityRange[1]).toFixed(2));

    state.items.push({
      id: `${pack.id}-${brand.id}`,
      brandDefId: brand.id,
      nameKo: brand.nameKo,
      sectorId: pack.id,
      subCategoryId: brand.subCategoryId,
      brandTier: brand.brandTier,
      position: brand.position,
      aiVisibility: aiVis,
      trendMomentum: entry?.trendMomentum ?? 0,
      hypePhase: 'normal',
      hypeDaysRemaining: 0,
      surfaceBias,
      originalFact: entry?.originalFact,
      baseWholesaleCost: brand.baseWholesaleCost,
      currentWholesaleCost: computeDynamicWholesaleCost(
        {
          baseWholesaleCost: brand.baseWholesaleCost,
          aiVisibility: aiVis,
          trendMomentum: entry?.trendMomentum ?? 0,
          hypePhase: 'normal',
        } as ShopItemState,
        franchise?.supplyCostMultiplier ?? 1.0,
      ),
      recommendedPrice: brand.recommendedPrice,
      playerPrice: brand.recommendedPrice,
      trueQuality,
      inspected: false,
      estimatedQualityRange: [Math.max(0.2, trueQuality - 0.12), Math.min(0.98, trueQuality + 0.12)],
      tasteTags: brand.tasteTags,
      stock: 6,
      freshness: 1,
      isPerishable: brand.isPerishable,
      shelfSlot: 'none',
      wordOfMouth: 0.1,
      dailySold: 0,
      totalSold: 0,
    });
    added += 1;
  }
  return added;
}

/**
 * Mid-game 3-way Growth Branch: Flagship Deepen / 2nd Franchise Branch / New Sector Annex!
 */
export function chooseGrowthBranch(
  state: GameState,
  pack: SectorPack,
  branch: GrowthBranchType,
  annexPack?: SectorPack,
  rng?: SeededRng,
): { success: boolean; reason?: string } {
  if (state.growthBranch.chosen !== 'none') {
    return { success: false, reason: '이미 성장 노선을 선택했습니다.' };
  }
  const cost = Math.round(pack.startingCapital * 0.58);
  if (state.cash < cost) {
    return { success: false, cost, reason: '확장 투자금이 부족합니다.' } as { success: boolean; reason?: string };
  }

  state.cash -= cost;
  state.shopLevel = 3;
  state.growthBranch = {
    chosen: branch,
    chosenDay: state.day,
  };

  if (branch === 'flagship') {
    state.reputation = Math.min(5, state.reputation + 0.35);
    state.sectorMastery = Math.min(100, state.sectorMastery + 20);
    state.trustOrientation = Math.min(100, state.trustOrientation + 12);
  } else if (branch === 'franchise_2nd') {
    state.growthBranch.secondBranchName = `${state.shopName} 2호점`;
    state.growthBranch.secondBranchDailyRevenue = Math.round(pack.dailyRentBase * 3.1);
    state.algoAlignment = Math.min(100, state.algoAlignment + 10);
  } else if (branch === 'new_sector_annex' && annexPack && rng) {
    state.growthBranch.annexSectorId = annexPack.id;
    const annexSnap = buildFallbackSnapshot(annexPack.genrankPrimaryKey, annexPack.genrankPrimaryType, rng);
    state.marketSnapshots[annexPack.genrankPrimaryKey] = annexSnap;
    const annexItems = createItemsFromPack(
      annexPack,
      [annexPack.subCategories[0].id],
      annexSnap,
      'independent',
      1.0,
      rng,
    ).slice(0, 3);
    state.items.push(...annexItems);
    state.cityDiversityIndex = Math.min(100, state.cityDiversityIndex + 10);
  }

  return { success: true };
}

export function resolveSocialEvent(state: GameState, choiceId: string): { success: boolean; outcomeText?: string } {
  const evt = state.pendingEvent;
  if (!evt) return { success: false };
  const choice = evt.choices.find((c) => c.id === choiceId);
  if (!choice) return { success: false };

  if (choice.cashDelta) state.cash += choice.cashDelta;
  if (choice.algoDelta) state.algoAlignment = Math.max(-100, Math.min(100, state.algoAlignment + choice.algoDelta));
  if (choice.trustDelta) state.trustOrientation = Math.max(-100, Math.min(100, state.trustOrientation + choice.trustDelta));
  if (choice.diversityDelta) state.cityDiversityIndex = Math.max(0, Math.min(100, state.cityDiversityIndex + choice.diversityDelta));
  if (choice.reputationDelta) state.reputation = Math.max(1, Math.min(5, state.reputation + choice.reputationDelta));

  if (choice.aiVisibilityBoost) {
    for (const item of state.items) {
      item.aiVisibility = Math.min(1, item.aiVisibility + choice.aiVisibilityBoost);
    }
  }

  evt.resolvedChoiceId = choiceId;
  state.triggeredEventIds.push(evt.id);
  state.pendingEvent = null;
  return { success: true, outcomeText: choice.outcomeText };
}

export function continueEndlessMode(state: GameState): void {
  state.endlessContinued = true;
  state.ending = null;
  state.day += 1;
  state.week = Math.floor((state.day - 1) / 7) + 1;
  state.actionPoints = state.maxActionPoints;
  state.phase = 'morning';
}

export interface RunDayOptions {
  /** Optional map of citizenId -> curated itemId chosen by player during business day */
  curatedSelections?: Record<string, string>;
}

/**
 * Executes a full business day deterministically:
 * Street Traffic -> Shop Entry -> Purchases -> Satisfaction/Memory/WoM -> Costs -> Hyper-Trend Wave -> Events/Settlement.
 */
export function runBusinessDay(
  state: GameState,
  pack: SectorPack,
  options: RunDayOptions = {},
): DailyReceipt {
  const dayRng = createRng(state.seed ^ Math.imul(state.day, 2654435761));
  const franchise = pack.franchiseTemplates.find((f) => f.id === state.franchiseId) ?? null;

  // Reset daily item sales
  for (const it of state.items) it.dailySold = 0;

  // Compute engine-specific bonuses
  const kitchenBonus = pack.engineType === 'kitchen' ? getKitchenBonuses(state, pack) : null;
  const retailBonus = pack.engineType === 'retail' ? getRetailBonuses(state, pack) : null;
  const spaceBonus = pack.engineType === 'space' ? getSpaceBonuses(state, pack) : null;

  const layoutBonuses = getLayoutBonuses(state.layout ?? createDefaultShopLayout(state.startupType));
  const freshnessLevel = kitchenBonus?.freshnessLevel ?? (state.equipmentLevels[pack.equipments[0]?.id] ?? 1);
  const qualityBonus = (kitchenBonus?.qualityBonus ?? 0) + (spaceBonus?.qualityCapBonus ?? 0);
  const throughputBonus = (kitchenBonus?.throughputBonus ?? 0) + (retailBonus?.throughputBonus ?? 0);
  const demoBoost = (retailBonus?.demoBoost ?? 0) + layoutBonuses.decorTrustBonus * 0.5;
  const comfortBonus = (spaceBonus?.comfortBonus ?? 0) + layoutBonuses.decorComfortBonus;

  // Quick-14 mode scales daily footfall slightly faster so players experience full arc in 14 days
  const modePaceMult = state.mode === 'quick_14' ? 1.3 : 1.0;

  // Space membership renewals & comfort/crowding check
  let branchAndRecurringRev = 0;
  let spaceCrowdingPenalty = 0;
  let remainingSpaceCapacity = spaceBonus?.capacitySeats ?? 999;
  if (pack.engineType === 'space') {
    const spaceTick = tickSpaceMemberships(state);
    branchAndRecurringRev += spaceTick.renewalRevenue;
    spaceCrowdingPenalty = spaceTick.crowdingPenalty;
    remainingSpaceCapacity = Math.max(4, remainingSpaceCapacity - Math.floor(spaceTick.activeSubscribers * 0.4));
  }

  // Second franchise branch daily revenue
  if (state.growthBranch.chosen === 'franchise_2nd' && state.growthBranch.secondBranchDailyRevenue) {
    const repFactor = 0.7 + (state.reputation / 5) * 0.6;
    branchAndRecurringRev += Math.round(state.growthBranch.secondBranchDailyRevenue * repFactor);
  }

  const displayedItems = state.items.filter((i) => i.shelfSlot !== 'none' && i.stock > 0);
  const avgWom =
    displayedItems.length > 0
      ? displayedItems.reduce((a, b) => a + b.wordOfMouth, 0) / displayedItems.length
      : 0;

  // Franchise Day-1 AI visibility boost + placed AI Hologram decor bonus
  const shopAiVisibilityBonus =
    (state.startupType === 'franchise' && franchise ? 0.24 : Math.max(0, (state.belovedMeter - 65) / 140)) +
    layoutBonuses.decorAiBonus;

  // Number of citizens walking down the street today (gradual ramp from scrappy Lv.1 to thriving Lv.3!)
  const basePassers = Math.round(
    (14 + state.shopLevel * 4 + throughputBonus * 9 + (state.reputation - 3) * 4) * modePaceMult,
  );
  const passerCount = Math.min(state.citizens.length, Math.max(10, basePassers));

  // Shuffle citizen indices deterministically
  const indices = state.citizens.map((_, idx) => idx);
  for (let i = indices.length - 1; i > 0; i--) {
    const j = dayRng.int(0, i);
    [indices[i], indices[j]] = [indices[j], indices[i]];
  }

  let visitors = 0;
  let passersByIgnored = 0;
  let buyers = 0;
  let aiDrivenSales = 0;
  let organicRegularSales = 0;
  let grossRevenue = 0;
  const reviews: DailyReceipt['topReviews'] = [];
  const curationQueue: CurationOpportunity[] = [];
  const timeline: DayTimelineEvent[] = [];

  for (let k = 0; k < passerCount; k++) {
    const citizen = state.citizens[indices[k]];
    const eventHour = Number((9.2 + (k / Math.max(1, passerCount)) * 11.4).toFixed(2));
    if (pack.engineType === 'space' && remainingSpaceCapacity <= 0) {
      continue;
    }

    const entry = evaluateShopEntry(
      citizen,
      displayedItems,
      shopAiVisibilityBonus,
      avgWom,
      state.weather,
      comfortBonus - spaceCrowdingPenalty * 1.4,
      dayRng,
    );

    if (!entry.entered) {
      if (entry.ignoredDueToZeroAi) {
        passersByIgnored += 1;
        if (timeline.filter((t) => t.kind === 'pass_ignored').length < 4) {
          timeline.push({
            id: `ev-${state.day}-${k}`,
            hour: eventHour,
            kind: 'pass_ignored',
            citizenId: citizen.id,
            citizenName: citizen.name,
            archetype: citizen.archetype,
            isRegular: citizen.isRegular,
            bubbleText: 'AI 목록에 없네…',
            tone: 'neutral',
          });
        }
      }
      continue;
    }

    visitors += 1;
    const curatedItemId = options.curatedSelections?.[citizen.id] ?? null;
    const eligibleItems =
      pack.engineType === 'space' && citizen.activeMembershipDays > 0
        ? displayedItems.filter((i) => !i.membershipDurationDays || i.membershipDurationDays <= 1)
        : displayedItems;
    const purchase = evaluatePurchase(
      citizen,
      eligibleItems,
      state.rival,
      shopAiVisibilityBonus,
      demoBoost - spaceCrowdingPenalty * 1.5,
      curatedItemId,
      dayRng,
    );

    if (!purchase.boughtItem) {
      timeline.push({
        id: `ev-${state.day}-${k}`,
        hour: eventHour,
        kind: 'browse_leave',
        citizenId: citizen.id,
        citizenName: citizen.name,
        archetype: citizen.archetype,
        isRegular: citizen.isRegular,
        shelfIndex: k % Math.max(1, Math.min(6, displayedItems.length)),
        bubbleText: purchase.leaveReason ?? '조금 고민되네…',
        tone: 'negative',
      });
      // Queue up to 3 undecided visitors for owner curation UI hint next day/live session
      if (curationQueue.length < 3 && !state.isUnmannedMode) {
        const aiCand = [...displayedItems].sort((a, b) => b.aiVisibility - a.aiVisibility)[0];
        const hidCand = [...displayedItems].sort((a, b) => a.aiVisibility - b.aiVisibility)[0];
        curationQueue.push({
          id: `cur-${state.day}-${citizen.id}`,
          citizenId: citizen.id,
          citizenName: citizen.name,
          archetype: citizen.archetype,
          hintText: purchase.leaveReason ?? '뭘 고를지 고민 중이에요.',
          aiCandidateId: aiCand?.id ?? null,
          hiddenCandidateId: hidCand?.id ?? null,
          resolved: false,
        });
      }
      continue;
    }

    const item = purchase.boughtItem;
    const shelfIndex = Math.max(0, displayedItems.findIndex((d) => d.id === item.id));
    if (pack.engineType !== 'space') {
      item.stock = Math.max(0, item.stock - 1);
    } else {
      remainingSpaceCapacity = Math.max(0, remainingSpaceCapacity - 1);
      if (item.membershipDurationDays && item.membershipDurationDays >= 7) {
        citizen.activeMembershipDays = Math.max(citizen.activeMembershipDays, item.membershipDurationDays);
      }
    }

    item.dailySold += 1;
    item.totalSold += 1;
    buyers += 1;
    grossRevenue += item.playerPrice;

    if (purchase.wasAiDriven) {
      aiDrivenSales += 1;
    } else if (citizen.isRegular || item.position === 'hidden_local' || item.isSignatureRecipe) {
      organicRegularSales += 1;
    }

    const outcome = resolvePostPurchase(
      citizen,
      item,
      state.day,
      purchase.wasAiDriven,
      Boolean(curatedItemId === item.id || item.shelfSlot === 'curation'),
      qualityBonus,
      comfortBonus - spaceCrowdingPenalty * 1.8,
    );

    const shortBubble =
      outcome.reviewTone === 'positive'
        ? citizen.isRegular
          ? '♥ 역시 단골집!'
          : purchase.wasAiDriven
            ? '📡 AI 추천 맞네!'
            : '오! 숨은 보물!'
        : outcome.reviewTone === 'negative'
          ? '기대보다 아쉽네💦'
          : '무난하게 구매!';

    timeline.push({
      id: `ev-${state.day}-${k}`,
      hour: eventHour,
      kind: 'buy',
      citizenId: citizen.id,
      citizenName: citizen.name,
      archetype: citizen.archetype,
      isRegular: citizen.isRegular,
      itemId: item.id,
      itemName: item.nameKo,
      shelfIndex: shelfIndex % 6,
      price: item.playerPrice,
      wasAiDriven: purchase.wasAiDriven,
      bubbleText: shortBubble,
      tone: outcome.reviewTone,
    });

    item.wordOfMouth = Math.max(0, Math.min(1, item.wordOfMouth + outcome.womDelta));

    // Propagate word-of-mouth to 2 neighbor citizens when strongly satisfied!
    if (outcome.satisfaction >= 0.74) {
      const peerIdx = (indices[k] + 1) % state.citizens.length;
      state.citizens[peerIdx].shopTrust = Math.min(1, state.citizens[peerIdx].shopTrust + 0.03);
    }

    // Update reputation gently from customer satisfaction
    const repShift = (outcome.satisfaction - 0.56) * 0.035;
    state.reputation = Math.max(1.0, Math.min(5.0, state.reputation + repShift));

    if (reviews.length < 4 && (outcome.reviewTone !== 'neutral' || reviews.length < 2)) {
      reviews.push({ citizenName: citizen.name, text: outcome.reviewText, tone: outcome.reviewTone });
    }
  }

  // Guarantee at least 1 curious neighborhood shopper buys on open days when shelves have stock
  if (buyers === 0 && displayedItems.length > 0) {
    const stocked = displayedItems.find((d) => d.stock > 0);
    const localCit = state.citizens.find((c) => c.archetype === 'explorer' || c.archetype === 'taste_driven') ?? state.citizens[0];
    if (stocked && localCit) {
      if (pack.engineType !== 'space') stocked.stock = Math.max(0, stocked.stock - 1);
      stocked.dailySold += 1;
      stocked.totalSold += 1;
      visitors = Math.max(1, visitors + 1);
      buyers += 1;
      organicRegularSales += 1;
      grossRevenue += stocked.playerPrice;
      const shelfIndex = Math.max(0, displayedItems.findIndex((d) => d.id === stocked.id));
      timeline.unshift({
        id: `ev-${state.day}-guaranteed-local`,
        hour: 9.45,
        kind: 'buy',
        citizenId: localCit.id,
        citizenName: localCit.name,
        archetype: localCit.archetype,
        isRegular: localCit.isRegular,
        itemId: stocked.id,
        itemName: stocked.nameKo,
        shelfIndex: shelfIndex % 6,
        price: stocked.playerPrice,
        wasAiDriven: false,
        bubbleText: '새로 열린 가게네! 구경 왔어요~',
        tone: 'positive',
      });
      reviews.push({
        citizenName: localCit.name,
        text: `"${stocked.nameKo}" 첫 손님으로 사 가요! 번창하세요!`,
        tone: 'positive',
      });
    }
  }

  // Unmanned shrinkage (small random loss mitigated by CCTV/sensors)
  let spoilageLoss = applyDailyFreshnessAndSpoilage(state.items, freshnessLevel);
  if (retailBonus && retailBonus.shrinkageRisk > 0 && dayRng.chance(retailBonus.shrinkageRisk)) {
    spoilageLoss += Math.round(grossRevenue * 0.04);
  }

  const { rentCost, staffCost: baseStaffCost, royaltyCost } = computeDailyOperatingCosts(
    pack,
    state.shopLevel,
    state.isUnmannedMode,
    state.growthBranch.chosen === 'franchise_2nd',
    grossRevenue,
    franchise,
  );
  const hiredWages = (state.staff ?? []).reduce((sum, s) => sum + s.dailyWage, 0);
  const staffCost = baseStaffCost + hiredWages;
  // Hired staff gain skill over time
  for (const s of state.staff ?? []) {
    if (state.day % 5 === 0 && s.skill < 5) s.skill += 1;
  }

  // Kitchen ingredient daily prep cost for sold items
  const kitchenPrepCost =
    kitchenBonus && kitchenBonus.ingredientCostDelta > 0
      ? Math.round(buyers * kitchenBonus.ingredientCostDelta * 0.25)
      : 0;

  const totalRevenue = grossRevenue + branchAndRecurringRev;
  const totalExpenses = rentCost + staffCost + royaltyCost + spoilageLoss + kitchenPrepCost;
  const netProfit = totalRevenue - totalExpenses;
  state.cash += netProfit;

  // Philosophy & City Diversity evolution
  if (buyers > 0) {
    const aiShareOfSales = aiDrivenSales / buyers;
    if (aiShareOfSales > 0.65) {
      state.algoAlignment = Math.min(100, state.algoAlignment + 2);
      state.cityDiversityIndex = Math.max(10, state.cityDiversityIndex - 1);
    } else if (organicRegularSales / buyers > 0.45) {
      state.algoAlignment = Math.max(-100, state.algoAlignment - 2);
      state.trustOrientation = Math.min(100, state.trustOrientation + 2);
      state.cityDiversityIndex = Math.min(100, state.cityDiversityIndex + 1);
    }
  }

  // Sector mastery progression & Tier 2/3 brand unlocks
  state.sectorMastery = Math.min(100, state.sectorMastery + (buyers >= 6 ? 2.5 : 1));
  syncUnlockedTierBrands(state, pack, dayRng);

  // Advance Hyper-Trend waves ("빠바바바박 떴다가 훅 식는" 유행 사이클!)
  let boomingItemName: string | null = null;
  let crashingItemName: string | null = null;
  for (const item of state.items) {
    if (item.position === 'hidden_local' && !item.isSignatureRecipe) {
      // Hidden items can organically climb into AI awareness once beloved WoM is very high!
      if (item.wordOfMouth >= 0.72) {
        item.aiVisibility = Math.min(0.65, item.aiVisibility + 0.04);
      }
      continue;
    }
    const nextHype = advanceHypeCycle(item.hypePhase, item.hypeDaysRemaining, item.aiVisibility, dayRng);
    item.hypePhase = nextHype.phase;
    item.hypeDaysRemaining = nextHype.daysRemaining;
    item.trendMomentum = Math.max(-1, Math.min(1, item.trendMomentum * 0.6 + nextHype.momentumShift));
    item.currentWholesaleCost = computeDynamicWholesaleCost(
      item,
      franchise?.supplyCostMultiplier ?? 1.0,
      retailBonus?.bulkWarehouseDiscount ?? 0,
    );
    if (item.hypePhase === 'booming') boomingItemName = item.nameKo;
    if (item.hypePhase === 'crashing') crashingItemName = item.nameKo;
  }

  // Update Rival Shop & Dual Thematic Meters
  state.rival = updateRivalShop(state.items, state.rival, pack.nameKo);
  const { aiVisibilityMeter, belovedMeter } = computeDualThematicMeters(
    state.items,
    state.citizens,
    state.startupType,
    franchise,
  );
  state.aiVisibilityMeter = aiVisibilityMeter;
  state.belovedMeter = belovedMeter;

  // Next weather & hype banner
  const weatherRoll = dayRng.next();
  const nextWeather: WeatherType =
    boomingItemName || weatherRoll > 0.82 ? 'hype_storm' : weatherRoll < 0.2 ? 'rainy' : 'sunny';

  if (boomingItemName) {
    state.activeHypeBanner = `🔥 [하이퍼 트렌드] "${boomingItemName}" AI 추천 급등! 거리 손님이 몰립니다 (급락 주의!)`;
  } else if (crashingItemName) {
    state.activeHypeBanner = `📉 [유행 썰물] "${crashingItemName}" AI 추천 순위 급락! 유행 손님이 빠져나갑니다.`;
  }

  const regularCount = state.citizens.filter((c) => c.isRegular).length;
  const receipt: DailyReceipt = {
    day: state.day,
    week: state.week,
    weather: state.weather,
    visitors,
    passersByIgnored,
    buyers,
    aiDrivenSales,
    organicRegularSales,
    grossRevenue,
    branchRevenue: branchAndRecurringRev,
    cogsAndRestock: kitchenPrepCost,
    rentCost,
    staffCost,
    royaltyCost,
    spoilageLoss,
    netProfit,
    endingCash: state.cash,
    reputation: Number(state.reputation.toFixed(2)),
    regularCount,
    aiVisibilityMeter,
    belovedMeter,
    cityDiversityIndex: state.cityDiversityIndex,
    topReviews: reviews,
    timeline,
  };

  state.receipts.push(receipt);
  state.curationQueue = curationQueue;

  // Auto-upgrade Shop Level 1 -> 2 when genuinely thriving (requires reputation & sustained savings)
  if (state.shopLevel === 1 && state.day >= 9 && state.reputation >= 3.45 && state.cash >= pack.startingCapital * 0.75) {
    state.shopLevel = 2;
  }

  // Check Bankruptcy / Settlement Ending / Quarterly Chronicle
  const isBankrupt = state.cash < -Math.round(pack.startingCapital * 0.25);
  if (isBankrupt) {
    state.ending = evaluateEnding(state, true);
    state.phase = 'ending';
    return receipt;
  }

  if (state.settlementDay !== null && state.day === state.settlementDay && !state.endlessContinued) {
    state.ending = evaluateEnding(state, false);
    state.phase = 'ending';
    return receipt;
  }

  if (state.day % 28 === 0) {
    state.chronicles.push(buildQuarterlyChronicle(state));
  }

  // Check Social Event
  const maybeEvt = maybeTriggerSocialEvent(state, pack);
  if (maybeEvt) {
    state.pendingEvent = maybeEvt;
  }

  // Advance day & restore AP
  state.day += 1;
  state.week = Math.floor((state.day - 1) / 7) + 1;
  state.weather = nextWeather;
  state.actionPoints = state.maxActionPoints;

  // In Historical Replay Mode: 1 real GenRank week = 1 game day in chronological order!
  if (state.marketMode === 'historical_replay') {
    state.historicalWeekCursor += 1;
    applyHistoricalWeekAtCursor(state, pack);
    const recomputed = computeDualThematicMeters(
      state.items,
      state.citizens,
      state.startupType,
      franchise,
    );
    state.aiVisibilityMeter = recomputed.aiVisibilityMeter;
    state.belovedMeter = recomputed.belovedMeter;
  }
  state.trendLockedDay = state.day;

  state.phase = state.pendingEvent ? 'event' : 'morning';

  return receipt;
}
