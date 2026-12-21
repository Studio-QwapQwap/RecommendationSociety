import type { GameState, SectorPack } from '../types.ts';

/**
 * Type B: Retail / Specialty Merchandising Engine (+ Unmanned Shop Mode)
 * Handles demo/testing zones, bulk warehouse discounts, quality inspection, and Tier 1-3 brand unlocks.
 */
export function getRetailBonuses(state: GameState, pack: SectorPack): {
  demoBoost: number;
  throughputBonus: number;
  bulkWarehouseDiscount: number;
  shrinkageRisk: number;
} {
  let demoBoost = 0;
  let throughputBonus = 0;
  let bulkWarehouseDiscount = 0;
  let lossPreventionLevel = 1;

  for (const eq of pack.equipments) {
    const lvl = state.equipmentLevels[eq.id] ?? 1;
    if (eq.effectType === 'demo_boost') demoBoost += 0.12 + (lvl - 1) * 0.14;
    if (eq.effectType === 'throughput') throughputBonus += (lvl - 1) * 0.16;
    if (eq.effectType === 'freshness') bulkWarehouseDiscount += (lvl - 1) * 0.04;
    if (eq.effectType === 'loss_prevention') lossPreventionLevel = lvl;
  }

  // Unmanned shops (e.g. 무인 아이스크림점) have slight shrinkage/tidiness risk offset by CCTV/sensors
  const shrinkageRisk = state.isUnmannedMode ? Math.max(0.01, 0.055 - lossPreventionLevel * 0.015) : 0;

  return { demoBoost, throughputBonus, bulkWarehouseDiscount, shrinkageRisk };
}

/**
 * Inspects a product to reveal its trueQuality instead of an uncertain range.
 * Essential for Trust & Specialty strategies to separate genuine hidden gems from overhyped duds.
 */
export function inspectRetailItem(state: GameState, itemId: string): { success: boolean; reason?: string } {
  if (state.actionPoints < 1) {
    return { success: false, reason: '오늘의 행동력이 부족합니다.' };
  }
  const item = state.items.find((i) => i.id === itemId);
  if (!item) return { success: false, reason: '상품을 찾을 수 없습니다.' };
  if (item.inspected) return { success: false, reason: '이미 검수를 완료한 상품입니다.' };

  state.actionPoints -= 1;
  item.inspected = true;
  item.estimatedQualityRange = [item.trueQuality, item.trueQuality];
  state.trustOrientation = Math.min(100, state.trustOrientation + 4);

  return { success: true };
}

/**
 * Checks whether higher-tier brands (Tier 2 / Tier 3) can unlock based on sector mastery & reputation.
 */
export function getUnlockedBrandTier(state: GameState): 1 | 2 | 3 {
  if (state.reputation >= 4.1 && state.sectorMastery >= 45) return 3;
  if (state.reputation >= 3.3 && state.sectorMastery >= 18) return 2;
  return 1;
}
