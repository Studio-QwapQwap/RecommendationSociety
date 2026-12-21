import type { GameState, SectorPack } from '../types.ts';

/**
 * Type C: Space / Membership Service Engine (Fitness Gym, Study Cafe, Beauty Salon)
 * Handles space capacity, comfort/cleanliness score, hourly/daily passes, and recurring monthly memberships!
 */
export function getSpaceBonuses(state: GameState, pack: SectorPack): {
  comfortBonus: number;
  capacitySeats: number;
  qualityCapBonus: number;
} {
  let comfortBonus = 0;
  let capacitySeats = 14 + (state.shopLevel - 1) * 8;
  let qualityCapBonus = 0;

  for (const eq of pack.equipments) {
    const lvl = state.equipmentLevels[eq.id] ?? 1;
    if (eq.effectType === 'comfort') comfortBonus += 0.1 + (lvl - 1) * 0.14;
    if (eq.effectType === 'throughput') capacitySeats += (lvl - 1) * 5;
    if (eq.effectType === 'quality_cap') qualityCapBonus += (lvl - 1) * 0.1;
  }

  return {
    comfortBonus: Math.min(0.6, comfortBonus + state.comfortScore * 0.25),
    capacitySeats,
    qualityCapBonus,
  };
}

/**
 * Maintains/cleans space facilities to restore comfort score (preventing member churn).
 */
export function maintainSpaceFacility(state: GameState): { success: boolean; reason?: string } {
  if (state.actionPoints < 1) {
    return { success: false, reason: '행동력이 부족합니다.' };
  }
  state.actionPoints -= 1;
  state.comfortScore = Math.min(1, state.comfortScore + 0.28);
  state.trustOrientation = Math.min(100, state.trustOrientation + 3);
  return { success: true };
}

/**
 * Processes daily recurring occupancy & membership renewals for Space businesses.
 */
export function tickSpaceMemberships(state: GameState): {
  activeSubscribers: number;
  renewalRevenue: number;
  crowdingPenalty: number;
} {
  let active = 0;
  let renewalRevenue = 0;

  const monthlyPlan = state.items.find((i) => (i.membershipDurationDays ?? 1) >= 7);

  for (const c of state.citizens) {
    if (c.activeMembershipDays > 0) {
      c.activeMembershipDays -= 1;
      active += 1;

      // Auto-renewal when membership expires if citizen trusts the space & comfort is good!
      if (c.activeMembershipDays === 0 && monthlyPlan && c.shopTrust >= 0.35 && state.comfortScore >= 0.55) {
        c.activeMembershipDays = monthlyPlan.membershipDurationDays ?? 14;
        renewalRevenue += monthlyPlan.playerPrice;
      }
    }
  }

  state.activeSubscriberCount = active;
  // Daily comfort slightly degrades with high occupancy
  const occupancyLoad = Math.min(0.25, active * 0.008);
  state.comfortScore = Math.max(0.25, state.comfortScore - (0.06 + occupancyLoad));

  const crowdingPenalty = state.comfortScore < 0.5 ? (0.55 - state.comfortScore) * 1.1 : 0;
  return { activeSubscribers: active, renewalRevenue, crowdingPenalty };
}
