import type { GameState, SectorPack, ShopItemState } from '../types.ts';
import type { SeededRng } from '../prng.ts';
import { AI_SURFACE_IDS } from '../genrank.ts';

/**
 * Type A: Kitchen / Manufacturing Engine
 * Handles ingredient quality tiers, kitchen equipment effects, and Signature New Recipe Development!
 */
export function getKitchenBonuses(state: GameState, pack: SectorPack): {
  freshnessLevel: number;
  qualityBonus: number;
  throughputBonus: number;
  ingredientCostDelta: number;
} {
  let freshnessLevel = 0;
  let qualityBonus = 0;
  let throughputBonus = 0;

  for (const eq of pack.equipments) {
    const lvl = state.equipmentLevels[eq.id] ?? 1;
    if (eq.effectType === 'freshness') freshnessLevel += lvl;
    if (eq.effectType === 'quality_cap') qualityBonus += (lvl - 1) * 0.08;
    if (eq.effectType === 'throughput') throughputBonus += (lvl - 1) * 0.15;
  }

  let ingredientQualitySum = 0;
  let ingredientCostDelta = 0;
  if (pack.ingredients && pack.ingredients.length > 0) {
    for (const ing of pack.ingredients) {
      const selectedTier = state.ingredientTiers[ing.id] ?? 2;
      const tierDef = ing.tiers.find((t) => t.tier === selectedTier) ?? ing.tiers[0];
      if (tierDef) {
        ingredientQualitySum += tierDef.qualityBonus;
        ingredientCostDelta += tierDef.costPerUnit;
      }
    }
    qualityBonus += ingredientQualitySum / pack.ingredients.length;
  }

  return { freshnessLevel, qualityBonus, throughputBonus, ingredientCostDelta };
}

export interface DevelopRecipeResult {
  success: boolean;
  reason?: string;
  newItem?: ShopItemState;
  cost: number;
}

/**
 * Independent (or autonomous) kitchen owners can develop original Signature New Menus!
 * Starts with 0 AI visibility (invisible to algorithms), high true quality, and strong word-of-mouth potential.
 */
export function developSignatureRecipe(
  state: GameState,
  pack: SectorPack,
  baseId: string,
  accentId: string,
  styleId: string,
  customName: string,
  rng: SeededRng,
): DevelopRecipeResult {
  if (pack.engineType !== 'kitchen' || !pack.recipeComponents) {
    return { success: false, reason: '이 업종은 신메뉴 개발을 지원하지 않습니다.', cost: 0 };
  }
  if (state.startupType === 'franchise') {
    return {
      success: false,
      reason: '프랜차이즈 가맹점은 본사 규정에 따라 임의 신메뉴를 출시할 수 없습니다!',
      cost: 0,
    };
  }
  if (state.actionPoints < 1) {
    return { success: false, reason: '오늘의 행동력이 부족합니다.', cost: 0 };
  }

  const devCost = Math.round(pack.startingCapital * 0.04);
  if (state.cash < devCost) {
    return { success: false, reason: '신메뉴 개발 재료비가 부족합니다.', cost: devCost };
  }

  const base = pack.recipeComponents.find((c) => c.id === baseId && c.kind === 'base');
  const accent = pack.recipeComponents.find((c) => c.id === accentId && c.kind === 'accent');
  const style = pack.recipeComponents.find((c) => c.id === styleId && c.kind === 'style');
  if (!base || !accent || !style) {
    return { success: false, reason: '베이스·포인트·조리법 조합을 선택해 주세요.', cost: 0 };
  }

  state.cash -= devCost;
  state.actionPoints -= 1;
  state.signatureRecipeCount += 1;

  const sampleBaseItem = state.items[0];
  const baseWholesale = Math.max(
    1000,
    Math.round(((sampleBaseItem?.baseWholesaleCost ?? 6000) + base.costDelta + accent.costDelta + style.costDelta) / 100) * 100,
  );
  const recommendedPrice = Math.round((baseWholesale * 2.15) / 100) * 100;

  const { qualityBonus } = getKitchenBonuses(state, pack);
  const trueQuality = rng.clamp(
    0.72 + base.qualityBonus + accent.qualityBonus + style.qualityBonus + qualityBonus * 0.5 + rng.range(-0.04, 0.08),
    0.58,
    0.98,
  );

  const surfaceBias = {} as Record<(typeof AI_SURFACE_IDS)[number], number>;
  for (const s of AI_SURFACE_IDS) surfaceBias[s] = 0.04; // Invisible to AI at launch!

  const nameKo = customName.trim() || `${style.nameKo} ${accent.nameKo} ${base.nameKo}`;
  const newItem: ShopItemState = {
    id: `sig-${state.day}-${state.signatureRecipeCount}`,
    brandDefId: 'signature-custom',
    nameKo,
    sectorId: state.sectorId,
    subCategoryId: state.unlockedSubCategoryIds[0] ?? pack.subCategories[0].id,
    brandTier: state.signatureRecipeCount >= 2 ? 3 : 2,
    position: 'hidden_local',
    aiVisibility: 0.04,
    trendMomentum: 0.05,
    hypePhase: 'normal',
    hypeDaysRemaining: 0,
    surfaceBias,
    baseWholesaleCost: baseWholesale,
    currentWholesaleCost: baseWholesale,
    recommendedPrice,
    playerPrice: recommendedPrice,
    trueQuality,
    inspected: true, // Owner created it personally!
    estimatedQualityRange: [trueQuality, trueQuality],
    tasteTags: [accent.tasteTag, style.tasteTag],
    stock: 12,
    freshness: 1,
    isPerishable: true,
    shelfSlot: 'curation',
    wordOfMouth: 0.18, // Early tasting buzz
    isSignatureRecipe: true,
    dailySold: 0,
    totalSold: 0,
  };

  state.items.push(newItem);
  state.algoAlignment = Math.max(-100, state.algoAlignment - 8);
  state.trustOrientation = Math.min(100, state.trustOrientation + 8);
  state.sectorMastery = Math.min(100, state.sectorMastery + 6);

  return { success: true, newItem, cost: devCost };
}
