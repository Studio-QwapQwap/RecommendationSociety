import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import {
  ALL_SECTOR_PACKS,
  getSectorPackById,
} from '../src/sim/sectors/index.ts';
import {
  applyLiveGenRankSnapshot,
  assignShelfSlot,
  buildCustomerConsultPrompt,
  chooseGrowthBranch,
  continueEndlessMode,
  createNewGame,
  movePlacedObject,
  orderDeliveryBox,
  orderStock,
  resolveCustomerConsultChoice,
  resolveSocialEvent,
  runBusinessDay,
  setItemPrice,
  stockDeliveryBox,
  upgradeEquipment,
} from '../src/sim/engine.ts';
import { developSignatureRecipe } from '../src/sim/engines/kitchen.ts';
import { inspectRetailItem } from '../src/sim/engines/retail.ts';
import { maintainSpaceFacility } from '../src/sim/engines/space.ts';
import { normalizeGenRankPayload } from '../src/sim/genrank.ts';
import { createRng } from '../src/sim/prng.ts';
import type { GameState, SectorPack } from '../src/sim/types.ts';

type BotStrategy = 'mindless_ai' | 'trend_smart' | 'trust_hidden' | 'hybrid';

function runBotCampaign(
  pack: SectorPack,
  strategy: BotStrategy,
  seed: number,
  days = 28,
): GameState {
  const startupType =
    strategy === 'mindless_ai' || strategy === 'trend_smart' ? 'franchise' : 'independent';
  const state = createNewGame({
    seed,
    pack,
    mode: 'standard_28',
    startupType,
  });
  const botRng = createRng(seed + 999);

  for (let d = 1; d <= days; d++) {
    if (state.phase === 'ending') break;

    if (state.pendingEvent) {
      const choice =
        strategy === 'mindless_ai' || strategy === 'trend_smart'
          ? state.pendingEvent.choices[0]
          : state.pendingEvent.choices[state.pendingEvent.choices.length - 1];
      resolveSocialEvent(state, choice.id);
    }

    // Strategy-specific daily prep
    const byAi = [...state.items].sort((a, b) => b.aiVisibility - a.aiVisibility);
    const byHidden = [...state.items].sort((a, b) => a.aiVisibility - b.aiVisibility);

    if (strategy === 'mindless_ai') {
      // Mindlessly overstocks #1 AI item at greedy +30% markup, ignores equipment/inspection
      const top = byAi[0];
      if (top) {
        assignShelfSlot(state, top.id, 'window');
        setItemPrice(state, top.id, Math.round(top.recommendedPrice * 1.32));
        if (pack.engineType !== 'space' && top.stock < 22) {
          orderStock(state, top.id, 14);
        }
      }
    } else if (strategy === 'trend_smart') {
      const top = byAi[0];
      const second = byAi[1];
      if (top) {
        assignShelfSlot(state, top.id, 'window');
        setItemPrice(state, top.id, Math.round(top.recommendedPrice * 0.99));
        if (pack.engineType !== 'space' && top.stock < 12) orderStock(state, top.id, 8);
      }
      if (second) {
        assignShelfSlot(state, second.id, 'main');
        setItemPrice(state, second.id, Math.round(second.recommendedPrice * 1.02));
        if (pack.engineType !== 'space' && second.stock < 10) orderStock(state, second.id, 6);
      }
      if (d === 7 && state.cash > pack.startingCapital * 0.35) {
        upgradeEquipment(state, pack, pack.equipments[2].id);
      }
    } else if (strategy === 'trust_hidden') {
      // Independent strategy: develops signature menu (kitchen), inspects/curates hidden gems (retail), maintains space
      if (pack.engineType === 'kitchen' && d === 2 && pack.recipeComponents) {
        const b = pack.recipeComponents.find((c) => c.kind === 'base');
        const a = pack.recipeComponents.find((c) => c.kind === 'accent');
        const s = pack.recipeComponents.find((c) => c.kind === 'style');
        if (b && a && s) {
          developSignatureRecipe(state, pack, b.id, a.id, s.id, '', botRng);
        }
      }
      if (pack.engineType === 'retail') {
        const uninspected = byHidden.find((i) => !i.inspected);
        if (uninspected) inspectRetailItem(state, uninspected.id);
      }
      if (pack.engineType === 'space' && state.comfortScore < 0.72) {
        maintainSpaceFacility(state);
      }

      const hidden = byHidden[0];
      const mid = byAi[Math.min(1, byAi.length - 1)];
      if (hidden) {
        assignShelfSlot(state, hidden.id, 'curation');
        setItemPrice(state, hidden.id, Math.round(hidden.recommendedPrice * 0.96));
        if (pack.engineType !== 'space' && hidden.stock < 10) orderStock(state, hidden.id, 8);
      }
      if (mid && mid.id !== hidden?.id) {
        assignShelfSlot(state, mid.id, 'window');
        setItemPrice(state, mid.id, Math.round(mid.recommendedPrice * 0.98));
        if (pack.engineType !== 'space' && mid.stock < 8) orderStock(state, mid.id, 6);
      }
      if (d === 8 && state.cash > pack.startingCapital * 0.3) {
        upgradeEquipment(state, pack, pack.equipments[0].id);
      }
    } else {
      // Hybrid strategy: AI window traffic + curated hidden gem + fair prices
      const top = byAi[0];
      const hidden = byHidden[0];
      if (top) {
        assignShelfSlot(state, top.id, 'window');
        setItemPrice(state, top.id, Math.round(top.recommendedPrice * 1.0));
        if (pack.engineType !== 'space' && top.stock < 10) orderStock(state, top.id, 7);
      }
      if (hidden && hidden.id !== top?.id) {
        assignShelfSlot(state, hidden.id, 'curation');
        setItemPrice(state, hidden.id, Math.round(hidden.recommendedPrice * 1.02));
        if (pack.engineType !== 'space' && hidden.stock < 10) orderStock(state, hidden.id, 7);
      }
      if (pack.engineType === 'space' && state.comfortScore < 0.75) {
        maintainSpaceFacility(state);
      }
    }

    // Curate queued visitors for trust/hybrid strategies
    const curatedSelections: Record<string, string> = {};
    if (strategy === 'trust_hidden' || strategy === 'hybrid') {
      for (const opp of state.curationQueue) {
        if (opp.hiddenCandidateId) curatedSelections[opp.citizenId] = opp.hiddenCandidateId;
      }
    }

    runBusinessDay(state, pack, { curatedSelections });
  }

  return state;
}

describe('Recommendation Society — Phase 1 Simulation & Balance Tests', () => {
  it('loads all 29 SectorPacks cleanly across 3 operational engines', () => {
    assert.equal(ALL_SECTOR_PACKS.length, 29, 'Expected 29 total SectorPacks');
    const kitchenCount = ALL_SECTOR_PACKS.filter((p) => p.engineType === 'kitchen').length;
    const retailCount = ALL_SECTOR_PACKS.filter((p) => p.engineType === 'retail').length;
    const spaceCount = ALL_SECTOR_PACKS.filter((p) => p.engineType === 'space').length;
    assert.equal(kitchenCount, 15);
    assert.equal(retailCount, 11);
    assert.equal(spaceCount, 3);

    // Every single pack must run 14 days cleanly with zero NaN or crash
    for (const pack of ALL_SECTOR_PACKS) {
      const state = runBotCampaign(pack, 'hybrid', 42, 14);
      assert.ok(Number.isFinite(state.cash), `${pack.id}: cash is finite`);
      assert.ok(Number.isFinite(state.reputation), `${pack.id}: reputation is finite`);
      assert.ok(state.receipts.length >= 1, `${pack.id}: produced receipts`);
    }
  });

  it('produces 100% deterministic results for identical seeds', () => {
    const chicken = getSectorPackById('chicken');
    const runA = runBotCampaign(chicken, 'hybrid', 20270111, 14);
    const runB = runBotCampaign(chicken, 'hybrid', 20270111, 14);
    assert.equal(runA.cash, runB.cash);
    assert.equal(runA.reputation, runB.reputation);
    assert.equal(runA.belovedMeter, runB.belovedMeter);
    assert.equal(runA.aiVisibilityMeter, runB.aiVisibilityMeter);
  });

  it('prevents mindless AI-#1 greedy strategy from dominating thoughtful strategies', () => {
    const seeds = [101, 202, 303, 404, 505, 606, 707, 808];
    const testSectors = ['chicken', 'electronics', 'supermarket_daiso', 'study_cafe'];

    for (const sectorId of testSectors) {
      const pack = getSectorPackById(sectorId);
      const totals: Record<BotStrategy, { cash: number; beloved: number; survived: number }> = {
        mindless_ai: { cash: 0, beloved: 0, survived: 0 },
        trend_smart: { cash: 0, beloved: 0, survived: 0 },
        trust_hidden: { cash: 0, beloved: 0, survived: 0 },
        hybrid: { cash: 0, beloved: 0, survived: 0 },
      };

      for (const s of seeds) {
        for (const strat of Object.keys(totals) as BotStrategy[]) {
          const res = runBotCampaign(pack, strat, s, 28);
          totals[strat].cash += res.cash;
          totals[strat].beloved += res.belovedMeter;
          if (res.ending?.id !== 'vanished_shop') totals[strat].survived += 1;
        }
      }

      const avgMindless = totals.mindless_ai.cash / seeds.length;
      const avgHybrid = totals.hybrid.cash / seeds.length;
      const avgTrust = totals.trust_hidden.cash / seeds.length;

      assert.ok(
        avgMindless < avgHybrid,
        `${sectorId}: mindless AI greedy (${Math.round(avgMindless)}) must NOT beat hybrid (${Math.round(avgHybrid)})`,
      );
      assert.ok(
        totals.trust_hidden.beloved >= totals.mindless_ai.beloved,
        `${sectorId}: trust strategy should build higher belovedMeter than mindless AI`,
      );
      assert.ok(
        avgTrust > -pack.startingCapital * 0.25,
        `${sectorId}: trust/independent strategy should stay viable (${Math.round(avgTrust)})`,
      );
    }
  });

  it('supports Franchise vs Independent contrast, Growth Branches, and Endless Continuation', () => {
    const chicken = getSectorPackById('chicken');
    const electronics = getSectorPackById('electronics');

    const franchiseState = createNewGame({
      seed: 777,
      pack: chicken,
      mode: 'standard_28',
      startupType: 'franchise',
    });
    const indepState = createNewGame({
      seed: 777,
      pack: chicken,
      mode: 'standard_28',
      startupType: 'independent',
    });

    // Franchise starts with higher AI visibility, lower cash (join fee), and cannot develop custom signature recipes
    assert.ok(franchiseState.aiVisibilityMeter > indepState.aiVisibilityMeter);
    assert.ok(franchiseState.cash < indepState.cash);

    const rng = createRng(777);
    const frRec = developSignatureRecipe(
      franchiseState,
      chicken,
      chicken.recipeComponents![0].id,
      chicken.recipeComponents![3].id,
      chicken.recipeComponents![6].id,
      '불법메뉴',
      rng,
    );
    assert.equal(frRec.success, false, 'Franchise must block custom signature recipe');

    const inRec = developSignatureRecipe(
      indepState,
      chicken,
      chicken.recipeComponents![0].id,
      chicken.recipeComponents![3].id,
      chicken.recipeComponents![6].id,
      '우리동네 비밀마늘치킨',
      rng,
    );
    assert.equal(inRec.success, true, 'Independent shop can develop signature recipes');
    assert.equal(inRec.newItem?.isSignatureRecipe, true);

    // Test Growth Branch: New Sector Annex adds electronics items into the chicken shop!
    indepState.cash = 5000000;
    const branchRes = chooseGrowthBranch(indepState, chicken, 'new_sector_annex', electronics, rng);
    assert.equal(branchRes.success, true);
    assert.ok(indepState.items.some((i) => i.sectorId === 'electronics'));

    // Test Settlement Ending -> Kairosoft-style Endless Continuation
    const finished = runBotCampaign(chicken, 'hybrid', 909, 28);
    assert.ok(finished.ending !== null, 'Should reach 28-day settlement ending');
    continueEndlessMode(finished);
    assert.equal(finished.ending, null);
    assert.equal(finished.endlessContinued, true);
    runBusinessDay(finished, chicken);
    assert.equal(finished.day, 30);
  });

  it('responds measurably to different live GenRank API v2 payloads', () => {
    const coffee = getSectorPackById('coffee');
    const stateA = createNewGame({ seed: 555, pack: coffee, mode: 'quick_14', startupType: 'independent' });
    const stateB = createNewGame({ seed: 555, pack: coffee, mode: 'quick_14', startupType: 'independent' });

    const snapA = normalizeGenRankPayload(
      'places-cafes',
      'category',
      {
        week_start: '2026-12-20',
        previous_week: '2026-12-13',
        methodology_version: 'v7.2',
        rankings: [
          { id: '1', slug: 'a', name: '컴포즈커피', rank: 1, score: 200, previous_rank: 4 },
          { id: '2', slug: 'b', name: '투썸', rank: 2, score: 60, previous_rank: 1 },
          { id: '3', slug: 'c', name: '메가커피', rank: 3, score: 45, previous_rank: 3 },
        ],
      },
      'LIVE',
    );
    const snapB = normalizeGenRankPayload(
      'places-cafes',
      'category',
      {
        week_start: '2026-12-27',
        previous_week: '2026-12-20',
        methodology_version: 'v7.2',
        rankings: [
          { id: '1', slug: 'a', name: '컴포즈커피', rank: 1, score: 90, previous_rank: 1 },
          { id: '2', slug: 'b', name: '투썸', rank: 2, score: 88, previous_rank: 6 },
          { id: '3', slug: 'c', name: '메가커피', rank: 3, score: 85, previous_rank: 2 },
        ],
      },
      'LIVE',
    );

    applyLiveGenRankSnapshot(stateA, coffee, snapA);
    applyLiveGenRankSnapshot(stateB, coffee, snapB);

    const rank2A = stateA.items.find((i) => i.brandDefId === 'b-2')!;
    const rank2B = stateB.items.find((i) => i.brandDefId === 'b-2')!;
    assert.notEqual(rank2A.aiVisibility, rank2B.aiVisibility);
    assert.notEqual(rank2A.currentWholesaleCost, rank2B.currentWholesaleCost);
    assert.equal(stateA.marketSnapshots['places-cafes'].status, 'LIVE');
  });

  it('triggers rich multi-week social dilemma events and endless quarterly chronicles', () => {
    const elec = getSectorPackById('electronics');
    const state = runBotCampaign(elec, 'hybrid', 12345, 28);
    assert.ok(
      state.triggeredEventIds.length >= 6,
      `Expected >=6 social events over 28 days, got ${state.triggeredEventIds.length}`,
    );

    continueEndlessMode(state);
    for (let d = 0; d < 28; d++) {
      if (state.pendingEvent) resolveSocialEvent(state, state.pendingEvent.choices[0].id);
      runBusinessDay(state, elec);
    }
    assert.ok(state.chronicles.length >= 1, 'Endless mode should issue Quarterly City Chronicles');
  });

  it('verifies end-to-end tycoon loop: shelf move, delivery box stock, consult, Day 1->Day 2 carryover & distinct trend lock', () => {
    const elec = getSectorPackById('electronics');
    const state = createNewGame({
      seed: 20270501,
      pack: elec,
      mode: 'standard_28',
      marketMode: 'historical_replay',
      useTestMarketData: true,
      startWeekIndex: 0,
      startupType: 'independent',
      shopName: '테스트 전자상점',
    });

    // 1. Verify Day 1 trend is locked
    assert.equal(state.day, 1);
    assert.equal(state.trendLockedDay, 1);
    const day1Week = state.activeEditionWeek;
    const day1TopItem = [...state.items].sort((a, b) => b.aiVisibility - a.aiVisibility)[0];
    assert.ok(day1TopItem, 'Day 1 must have a #1 trending item');

    // 2. Move a shelf on the 6x3 floor grid
    const shelf1 = state.layout.objects.find((o) => o.kind === 'shelf')!;
    const moveRes = movePlacedObject(state, shelf1.id, 3, 2);
    assert.equal(moveRes.success, true);
    assert.equal(shelf1.col, 3);
    assert.equal(shelf1.row, 2);

    // 3. Order two delivery boxes: stock 1 box today, leave 1 box outside to carry over into Day 2!
    const targetItem = state.items[0];
    const stockBeforeOrder = targetItem.stock;
    const box1Res = orderDeliveryBox(state, targetItem.id, 5);
    const box2Res = orderDeliveryBox(state, targetItem.id, 3);
    assert.equal(box1Res.success, true);
    assert.equal(box2Res.success, true);
    assert.equal(state.deliveryBoxes.length, 2);

    const stockRes = stockDeliveryBox(state, box1Res.boxId!);
    assert.equal(stockRes.success, true);
    assert.equal(targetItem.stock, stockBeforeOrder + 5);
    assert.equal(state.deliveryBoxes.length, 1);

    // 4. Customer consultation: ask purpose & sell AI item -> stock decreases & cash increases
    const consult = buildCustomerConsultPrompt(state)!;
    assert.ok(consult !== null);
    consult.purposeRevealed = true;
    const cashBeforeConsult = state.cash;
    const reqItem = state.items.find((i) => i.id === consult.requestedItemId)!;
    const reqStockBefore = reqItem.stock;
    const consultRes = resolveCustomerConsultChoice(state, consult, 'sell_ai');
    assert.ok(consultRes.cashDelta > 0);
    assert.equal(state.cash, cashBeforeConsult + consultRes.cashDelta);
    assert.equal(reqItem.stock, reqStockBefore - 1);

    // 5. Run Day 1 -> Day 2 transition
    const receipt = runBusinessDay(state, elec);
    assert.equal(receipt.day, 1);
    assert.ok(receipt.buyers >= 1, 'Day 1 must have at least 1 buyer');

    // 6. Verify Day 2 carryover: moved shelf, unstocked delivery box, remaining stock
    assert.equal(state.day, 2);
    assert.equal(state.trendLockedDay, 2);
    const movedShelfDay2 = state.layout.objects.find((o) => o.id === shelf1.id)!;
    assert.equal(movedShelfDay2.col, 3);
    assert.equal(movedShelfDay2.row, 2);
    assert.equal(state.deliveryBoxes.length, 1, 'Unstocked Day 1 delivery box must carry over to Day 2');

    // 7. Verify Day 2 GenRank trend DIFFERS from Day 1 trend!
    assert.notEqual(state.activeEditionWeek, day1Week, 'Day 2 edition week must advance from Day 1');
    const day2TopItem = [...state.items].sort((a, b) => b.aiVisibility - a.aiVisibility)[0];
    assert.notEqual(
      day2TopItem.id,
      day1TopItem.id,
      `Day 2 #1 trend (${day2TopItem.nameKo}) must differ from Day 1 #1 trend (${day1TopItem.nameKo})`,
    );
  });
});
