import type {
  Citizen,
  FranchiseDef,
  RivalShopState,
  SectorPack,
  ShopItemState,
} from './types.ts';

/**
 * Dynamic wholesale price ("AI Popularity Tax").
 * Top AI-recommended & booming items face wholesale demand surge & scarcity shock,
 * preventing mindless "only buy AI #1" strategies from dominating!
 */
export function computeDynamicWholesaleCost(
  item: ShopItemState,
  franchiseSupplyMultiplier: number,
  bulkWarehouseDiscount = 0,
): number {
  const aiPremium = 0.34 * item.aiVisibility;
  const momentumPremium = 0.16 * Math.max(0, item.trendMomentum);
  const boomShock = item.hypePhase === 'booming' ? 0.18 : item.hypePhase === 'peaked' ? 0.10 : 0;
  const raw =
    item.baseWholesaleCost *
    (1 + aiPremium + momentumPremium + boomShock) *
    franchiseSupplyMultiplier *
    (1 - bulkWarehouseDiscount);
  return Math.max(100, Math.round(raw / 50) * 50);
}

/**
 * Updates Rival Shop ("알고마트 / AI 트렌드 경쟁점") weekly/daily.
 * Rival aggressively stocks the top 3 AI-visibility items at razor-thin margins (96%~102% of rec price),
 * creating fierce price wars if the player ONLY chases AI #1 items.
 */
export function updateRivalShop(
  items: ShopItemState[],
  currentRival: RivalShopState,
  sectorNameKo: string,
): RivalShopState {
  const sortedByAi = [...items].sort((a, b) => b.aiVisibility - a.aiVisibility);
  const top3 = sortedByAi.slice(0, 3);
  const priceRatioByItemId: Record<string, number> = {};

  for (let i = 0; i < top3.length; i++) {
    const it = top3[i];
    // Rival undercuts slightly on #1 AI item to squeeze pure-trend margins
    priceRatioByItemId[it.id] = i === 0 ? 0.96 : i === 1 ? 0.99 : 1.02;
  }

  return {
    nameKo: currentRival.nameKo || `알고${sectorNameKo.slice(0, 4)}`,
    carriedItemIds: top3.map((i) => i.id),
    priceRatioByItemId,
    marketShare: currentRival.marketShare,
  };
}

/**
 * Computes daily freshness decay & overstock spoilage loss.
 */
export function applyDailyFreshnessAndSpoilage(
  items: ShopItemState[],
  freshnessEquipLevel: number,
): number {
  let spoilageLoss = 0;
  const preservationFactor = 1 - Math.min(0.6, freshnessEquipLevel * 0.18);

  for (const item of items) {
    if (item.stock <= 0) {
      item.freshness = 1;
      continue;
    }

    if (item.isPerishable) {
      const decay = 0.24 * preservationFactor;
      item.freshness = Math.max(0.15, item.freshness - decay);
      if (item.freshness <= 0.32) {
        const spoiledUnits = Math.max(1, Math.floor(item.stock * 0.35));
        item.stock = Math.max(0, item.stock - spoiledUnits);
        spoilageLoss += spoiledUnits * item.currentWholesaleCost;
        item.freshness = 0.65;
      }
    } else if (item.hypePhase === 'crashing' && item.stock > 10) {
      // Non-perishable hype crash dead-stock carrying penalty
      const deadStockFee = Math.round((item.stock - 10) * item.baseWholesaleCost * 0.05);
      spoilageLoss += deadStockFee;
    }
  }

  return spoilageLoss;
}

/**
 * Computes the dual thematic gauges shown on the top HUD:
 * - aiVisibilityMeter ("추천받는 정도" — cold cyan)
 * - belovedMeter ("사랑받는 정도" — warm gold/coral)
 */
export function computeDualThematicMeters(
  items: ShopItemState[],
  citizens: Citizen[],
  startupType: 'franchise' | 'independent',
  franchise: FranchiseDef | null,
): { aiVisibilityMeter: number; belovedMeter: number } {
  const activeDisplayed = items.filter((i) => i.shelfSlot !== 'none' && i.stock > 0);

  let aiAvg = 0;
  if (activeDisplayed.length > 0) {
    const weighted = activeDisplayed.reduce((acc, it) => {
      const slotWeight = it.shelfSlot === 'window' ? 1.6 : 1.0;
      return acc + it.aiVisibility * slotWeight;
    }, 0);
    const totalW = activeDisplayed.reduce((acc, it) => acc + (it.shelfSlot === 'window' ? 1.6 : 1.0), 0);
    aiAvg = weighted / totalW;
  }

  const franchiseBonus = startupType === 'franchise' && franchise ? 0.24 : 0;
  const aiVisibilityMeter = Math.round(Math.max(0, Math.min(100, (aiAvg + franchiseBonus) * 100)));

  const regularCount = citizens.filter((c) => c.isRegular).length;
  const avgTrust =
    citizens.reduce((acc, c) => acc + Math.max(0, c.shopTrust), 0) / Math.max(1, citizens.length);
  const avgWom =
    activeDisplayed.length > 0
      ? activeDisplayed.reduce((acc, it) => acc + it.wordOfMouth, 0) / activeDisplayed.length
      : 0;

  const belovedRaw = (regularCount / Math.max(1, citizens.length * 0.35)) * 55 + avgTrust * 30 + avgWom * 25;
  const belovedMeter = Math.round(Math.max(0, Math.min(100, belovedRaw)));

  return { aiVisibilityMeter, belovedMeter };
}

export function computeDailyOperatingCosts(
  pack: SectorPack,
  shopLevel: 1 | 2 | 3,
  isUnmannedMode: boolean,
  hasSecondBranch: boolean,
  grossRevenue: number,
  franchise: FranchiseDef | null,
): { rentCost: number; staffCost: number; royaltyCost: number } {
  const levelMult = shopLevel === 1 ? 1.25 : shopLevel === 2 ? 1.65 : 2.15;
  const rentCost = Math.round(pack.dailyRentBase * levelMult + (hasSecondBranch ? pack.dailyRentBase * 0.85 : 0));
  const staffCost = isUnmannedMode
    ? Math.round(pack.dailyStaffCostBase * 0.25) // Utilities, cleaning & maintenance
    : Math.round(pack.dailyStaffCostBase * levelMult + (hasSecondBranch ? pack.dailyStaffCostBase * 0.75 : 0));
  const royaltyCost = franchise ? Math.round(grossRevenue * franchise.royaltyRate) : 0;

  return { rentCost, staffCost, royaltyCost };
}
