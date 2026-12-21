import { create } from 'zustand';
import type {
  DailyReceipt,
  DayTimelineEvent,
  GameMode,
  GameState,
  GrowthBranchType,
  ShelfSlot,
  StartupType,
} from '../sim/types.ts';
import { getSectorPackById } from '../sim/sectors/index.ts';
import {
  applyLiveGenRankSnapshot,
  assignShelfSlot,
  chooseGrowthBranch,
  continueEndlessMode,
  createNewGame,
  orderStock,
  resolveSocialEvent,
  runBusinessDay,
  setItemPrice,
  unlockSubCategory,
  upgradeEquipment,
} from '../sim/engine.ts';
import { developSignatureRecipe } from '../sim/engines/kitchen.ts';
import { inspectRetailItem } from '../sim/engines/retail.ts';
import { maintainSpaceFacility } from '../sim/engines/space.ts';
import { createRng } from '../sim/prng.ts';
import { fetchSectorMarketSnapshot } from '../api/genrankClient.ts';
import { soundEngine } from '../audio/soundEngine.ts';

export type ScreenMode = 'title' | 'wizard' | 'playing';
export type DrawerTab = 'none' | 'stock' | 'facility' | 'market' | 'citizens' | 'recipe';

export interface LiveDayPlayback {
  pendingNextState: GameState;
  receipt: DailyReceipt;
  clockHour: number; // 9.0 .. 21.0
  nextEventIdx: number;
  liveRevenue: number;
  liveSoldCount: number;
  liveStockByItemId: Record<string, number>;
  dispatchedEvents: DayTimelineEvent[];
  recentLog: Array<{ id: string; text: string; tone: 'positive' | 'neutral' | 'negative' }>;
}

const SAVE_KEY = 'recommendation_society_save_v1';
let playbackTimerId: number | null = null;

function clearPlaybackTimer(): void {
  if (playbackTimerId !== null) {
    window.clearInterval(playbackTimerId);
    playbackTimerId = null;
  }
}

function persistState(state: GameState | null): void {
  try {
    if (!state) {
      localStorage.removeItem(SAVE_KEY);
      return;
    }
    localStorage.setItem(SAVE_KEY, JSON.stringify(state));
  } catch {
    // Ignore storage quota issues
  }
}

function loadPersistedState(): GameState | null {
  try {
    const raw = localStorage.getItem(SAVE_KEY);
    if (!raw) return null;
    const parsed = JSON.parse(raw) as GameState;
    if (!parsed || typeof parsed.sectorId !== 'string' || !Array.isArray(parsed.items)) return null;
    getSectorPackById(parsed.sectorId);
    return parsed;
  } catch {
    return null;
  }
}

function cloneState(s: GameState): GameState {
  return structuredClone(s);
}

interface GameStore {
  screen: ScreenMode;
  state: GameState | null;
  activeDrawer: DrawerTab;
  selectedCurations: Record<string, string>;
  curationModalOpen: boolean;
  cityMapOpen: boolean;
  tutorialDismissed: boolean;
  soundMuted: boolean;
  lastReceipt: DailyReceipt | null;
  eventOutcomeToast: string | null;
  toast: string | null;
  isDayAnimating: boolean;
  livePlayback: LiveDayPlayback | null;
  simSpeed: 1 | 2 | 3;
  syncingGenRank: boolean;
  hasSavedGame: boolean;

  goToTitle: () => void;
  goToWizard: () => void;
  resumeSavedGame: () => void;
  setDrawer: (tab: DrawerTab) => void;
  cycleSimSpeed: () => void;
  setCurationModalOpen: (open: boolean) => void;
  setCityMapOpen: (open: boolean) => void;
  dismissTutorial: () => void;
  toggleSoundMute: () => void;
  clearToast: () => void;

  startNewShop: (opts: {
    sectorId: string;
    startupType: StartupType;
    franchiseId?: string | null;
    mode: GameMode;
    shopName: string;
  }) => Promise<void>;

  syncLiveGenRank: (forceRefresh?: boolean) => Promise<void>;

  orderItem: (itemId: string, qty: number) => void;
  updateItemPrice: (itemId: string, price: number) => void;
  moveShelfSlot: (itemId: string, slot: ShelfSlot) => void;
  inspectItem: (itemId: string) => void;
  setIngredientTier: (ingredientId: string, tier: 1 | 2 | 3) => void;
  createSignatureRecipe: (baseId: string, accentId: string, styleId: string, name: string) => void;
  cleanSpaceFacility: () => void;
  buyEquipmentUpgrade: (equipId: string) => void;
  unlockSubCat: (subCatId: string) => void;
  pickGrowthBranch: (branch: GrowthBranchType, annexSectorId?: string) => void;
  queueCuration: (citizenId: string, itemId: string) => void;

  openBusinessDay: (instant?: boolean) => void;
  skipToCloseDay: () => void;
  closeReceiptModal: () => void;
  chooseSocialEventOption: (choiceId: string) => void;
  continueEndless: () => void;
}

export const useGameStore = create<GameStore>((set, get) => ({
  screen: 'title',
  state: null,
  activeDrawer: 'none',
  selectedCurations: {},
  curationModalOpen: false,
  cityMapOpen: false,
  tutorialDismissed: false,
  soundMuted: false,
  lastReceipt: null,
  eventOutcomeToast: null,
  toast: null,
  isDayAnimating: false,
  livePlayback: null,
  simSpeed: 1,
  syncingGenRank: false,
  hasSavedGame: Boolean(loadPersistedState()),

  goToTitle: () => {
    clearPlaybackTimer();
    set({ screen: 'title', activeDrawer: 'none', isDayAnimating: false, livePlayback: null });
  },
  goToWizard: () => {
    clearPlaybackTimer();
    set({ screen: 'wizard', activeDrawer: 'none', isDayAnimating: false, livePlayback: null });
  },
  resumeSavedGame: () => {
    const saved = loadPersistedState();
    if (!saved) return;
    set({
      state: saved,
      screen: 'playing',
      activeDrawer: 'none',
      lastReceipt: null,
      livePlayback: null,
      isDayAnimating: false,
      toast: `다시 돌아오셨네요! "${saved.shopName}" ${saved.day}일차 영업을 이어갑니다.`,
    });
    void get().syncLiveGenRank(false);
  },
  setDrawer: (tab) =>
    set((s) => ({ activeDrawer: s.activeDrawer === tab ? 'none' : tab })),
  cycleSimSpeed: () =>
    set((s) => ({ simSpeed: s.simSpeed === 1 ? 2 : s.simSpeed === 2 ? 3 : 1 })),
  setCurationModalOpen: (open) => set({ curationModalOpen: open }),
  setCityMapOpen: (open) => {
    soundEngine.playClick();
    set({ cityMapOpen: open });
  },
  dismissTutorial: () => set({ tutorialDismissed: true }),
  toggleSoundMute: () => set({ soundMuted: soundEngine.toggleMute() }),
  clearToast: () => set({ toast: null, eventOutcomeToast: null }),

  startNewShop: async ({ sectorId, startupType, franchiseId, mode, shopName }) => {
    clearPlaybackTimer();
    const pack = getSectorPackById(sectorId);
    const seed = Math.floor(Date.now() % 100000000);
    const nextState = createNewGame({
      seed,
      pack,
      mode,
      startupType,
      franchiseId,
      shopName,
    });
    persistState(nextState);
    set({
      state: nextState,
      screen: 'playing',
      activeDrawer: 'none',
      selectedCurations: {},
      lastReceipt: null,
      livePlayback: null,
      isDayAnimating: false,
      hasSavedGame: true,
      toast:
        startupType === 'franchise'
          ? `"${nextState.shopName}" 프랜차이즈 개업! AI 추천 버프로 첫날부터 손님이 몰립니다.`
          : `"${nextState.shopName}" 개인 창업 완료! AI 추천 0점에서 나만의 단골을 만들어 보세요.`,
    });

    await get().syncLiveGenRank(false);
  },

  syncLiveGenRank: async (forceRefresh = false) => {
    const current = get().state;
    if (!current) return;
    const pack = getSectorPackById(current.sectorId);
    set({ syncingGenRank: true });
    try {
      const snap = await fetchSectorMarketSnapshot(pack, current.seed, forceRefresh);
      const latest = get().state;
      if (!latest || latest.sectorId !== pack.id) return;
      const cloned = cloneState(latest);
      applyLiveGenRankSnapshot(cloned, pack, snap);
      persistState(cloned);
      if (snap.status === 'LIVE' || snap.status === 'CACHED') soundEngine.playAiPing();
      set({
        state: cloned,
        syncingGenRank: false,
        toast:
          snap.status === 'LIVE'
            ? `📡 GenRank.com 실시간 데이터(${snap.weekStart}) 연동 완료!`
            : snap.status === 'CACHED'
              ? `📡 GenRank.com 캐시 데이터(${snap.weekStart}) 적용 완료`
              : forceRefresh
                ? '프록시 미연결 상태 — 검증된 오프라인 기준 스냅샷으로 실행 중입니다.'
                : get().toast,
      });
    } catch {
      set({ syncingGenRank: false });
    }
  },

  orderItem: (itemId, qty) => {
    const cur = get().state;
    if (!cur || get().isDayAnimating) return;
    const cloned = cloneState(cur);
    const res = orderStock(cloned, itemId, qty);
    if (!res.success) {
      set({ toast: res.reason ?? '발주에 실패했습니다.' });
      return;
    }
    persistState(cloned);
    soundEngine.playClick();
    set({ state: cloned, toast: `재고 +${qty}개 발주 완료 (-₩${res.cost.toLocaleString()})` });
  },

  updateItemPrice: (itemId, price) => {
    const cur = get().state;
    if (!cur || get().isDayAnimating) return;
    const cloned = cloneState(cur);
    if (!setItemPrice(cloned, itemId, price)) return;
    persistState(cloned);
    set({ state: cloned });
  },

  moveShelfSlot: (itemId, slot) => {
    const cur = get().state;
    if (!cur || get().isDayAnimating) return;
    const cloned = cloneState(cur);
    if (!assignShelfSlot(cloned, itemId, slot)) {
      set({ toast: '해당 진열 슬롯이 가득 찼습니다. 매장을 확장하거나 다른 상품을 내려주세요.' });
      return;
    }
    persistState(cloned);
    soundEngine.playClick();
    set({ state: cloned });
  },

  inspectItem: (itemId) => {
    const cur = get().state;
    if (!cur || get().isDayAnimating) return;
    const cloned = cloneState(cur);
    const res = inspectRetailItem(cloned, itemId);
    if (!res.success) {
      set({ toast: res.reason ?? '검수에 실패했습니다.' });
      return;
    }
    const item = cloned.items.find((i) => i.id === itemId);
    persistState(cloned);
    soundEngine.playClick();
    set({
      state: cloned,
      toast: `🔍 "${item?.nameKo}" 검수 완료! 실제 품질 ${Math.round((item?.trueQuality ?? 0) * 100)}점 확인`,
    });
  },

  setIngredientTier: (ingredientId, tier) => {
    const cur = get().state;
    if (!cur || get().isDayAnimating) return;
    const cloned = cloneState(cur);
    cloned.ingredientTiers[ingredientId] = tier;
    persistState(cloned);
    soundEngine.playClick();
    set({ state: cloned, toast: `식자재 등급을 ${tier}단계로 변경했습니다.` });
  },

  createSignatureRecipe: (baseId, accentId, styleId, name) => {
    const cur = get().state;
    if (!cur || get().isDayAnimating) return;
    const pack = getSectorPackById(cur.sectorId);
    const cloned = cloneState(cur);
    const rng = createRng(cloned.seed + cloned.day * 37 + cloned.signatureRecipeCount * 13);
    const res = developSignatureRecipe(cloned, pack, baseId, accentId, styleId, name, rng);
    if (!res.success) {
      set({ toast: res.reason ?? '신메뉴 개발에 실패했습니다.' });
      return;
    }
    persistState(cloned);
    soundEngine.playSuccessSparkle();
    set({
      state: cloned,
      toast: `✨ 시그니처 신메뉴 "${res.newItem?.nameKo}" 개발 완료! (실제 품질 ${Math.round((res.newItem?.trueQuality ?? 0) * 100)}점)`,
    });
  },

  cleanSpaceFacility: () => {
    const cur = get().state;
    if (!cur || get().isDayAnimating) return;
    const cloned = cloneState(cur);
    const res = maintainSpaceFacility(cloned);
    if (!res.success) {
      set({ toast: res.reason ?? '시설 정비에 실패했습니다.' });
      return;
    }
    persistState(cloned);
    soundEngine.playClick();
    set({ state: cloned, toast: `🧹 공간 정비 완료! 쾌적도 ${Math.round(cloned.comfortScore * 100)}%` });
  },

  buyEquipmentUpgrade: (equipId) => {
    const cur = get().state;
    if (!cur || get().isDayAnimating) return;
    const pack = getSectorPackById(cur.sectorId);
    const cloned = cloneState(cur);
    const res = upgradeEquipment(cloned, pack, equipId);
    if (!res.success) {
      set({ toast: res.reason ?? '업그레이드에 실패했습니다.' });
      return;
    }
    persistState(cloned);
    soundEngine.playSuccessSparkle();
    set({ state: cloned, toast: `⚙️ 설비 업그레이드 완료! (-₩${res.cost.toLocaleString()})` });
  },

  unlockSubCat: (subCatId) => {
    const cur = get().state;
    if (!cur || get().isDayAnimating) return;
    const pack = getSectorPackById(cur.sectorId);
    const cloned = cloneState(cur);
    const rng = createRng(cloned.seed + cloned.day * 19);
    const res = unlockSubCategory(cloned, pack, subCatId, rng);
    if (!res.success) {
      set({ toast: res.reason ?? '세부 카테고리 해금 실패' });
      return;
    }
    persistState(cloned);
    soundEngine.playSuccessSparkle();
    set({ state: cloned, toast: '🎉 새로운 세부 카테고리 코너가 열렸습니다!' });
  },

  pickGrowthBranch: (branch, annexSectorId) => {
    const cur = get().state;
    if (!cur || get().isDayAnimating) return;
    const pack = getSectorPackById(cur.sectorId);
    const annexPack = annexSectorId ? getSectorPackById(annexSectorId) : undefined;
    const cloned = cloneState(cur);
    const rng = createRng(cloned.seed + cloned.day * 53);
    const res = chooseGrowthBranch(cloned, pack, branch, annexPack, rng);
    if (!res.success) {
      set({ toast: res.reason ?? '성장 분기 확장에 실패했습니다.' });
      return;
    }
    persistState(cloned);
    soundEngine.playSuccessSparkle();
    const msg =
      branch === 'flagship'
        ? '🏆 본점 플래그십 확장 완료! 매장 규모와 브랜드 위상이 크게 상승했습니다.'
        : branch === 'franchise_2nd'
          ? '🏢 프랜차이즈 2호점 출점 완료! 내일부터 2호점 매출이 합산됩니다.'
          : `🌈 신규 업종 별관("${annexPack?.nameKo}") 개업! 새로운 시장 손님이 유입됩니다.`;
    set({ state: cloned, toast: msg });
  },

  queueCuration: (citizenId, itemId) => {
    soundEngine.playClick();
    set((s) => ({
      selectedCurations: { ...s.selectedCurations, [citizenId]: itemId },
      toast: '💬 점주 추천 메모를 준비했습니다! 오늘 영업 시 해당 손님에게 전달됩니다.',
    }));
  },

  openBusinessDay: (instant = false) => {
    const cur = get().state;
    if (!cur || get().isDayAnimating || cur.pendingEvent || cur.ending) return;

    const pack = getSectorPackById(cur.sectorId);
    const nextState = cloneState(cur);
    const receipt = runBusinessDay(nextState, pack, {
      curatedSelections: get().selectedCurations,
    });

    if (instant) {
      persistState(nextState);
      if (receipt.netProfit >= 0) soundEngine.playCoin();
      else soundEngine.playEventChime();
      set({
        state: nextState,
        isDayAnimating: false,
        livePlayback: null,
        lastReceipt: receipt,
        selectedCurations: {},
        activeDrawer: 'none',
      });
      return;
    }

    // Initialize real-time 09:00 -> 21:00 live business-day playback!
    const liveStockByItemId: Record<string, number> = {};
    for (const it of cur.items) liveStockByItemId[it.id] = it.stock;

    const initialPlayback: LiveDayPlayback = {
      pendingNextState: nextState,
      receipt,
      clockHour: 9.0,
      nextEventIdx: 0,
      liveRevenue: 0,
      liveSoldCount: 0,
      liveStockByItemId,
      dispatchedEvents: [],
      recentLog: [
        {
          id: `open-${cur.day}`,
          text: `🔔 09:00 "${cur.shopName}" 오픈! 오늘 영업을 시작합니다.`,
          tone: 'neutral',
        },
      ],
    };

    soundEngine.playClick();
    set({
      isDayAnimating: true,
      livePlayback: initialPlayback,
      activeDrawer: 'none',
      curationModalOpen: false,
    });

    clearPlaybackTimer();
    playbackTimerId = window.setInterval(() => {
      const store = get();
      const pb = store.livePlayback;
      if (!pb) {
        clearPlaybackTimer();
        return;
      }

      // 1x: 12 business hours in ~16 seconds | 2x: ~8s | 3x: ~5.3s
      const stepHours = 0.075 * store.simSpeed;
      const nextHour = pb.clockHour + stepHours;
      const timeline = pb.receipt.timeline;

      let idx = pb.nextEventIdx;
      let rev = pb.liveRevenue;
      let sold = pb.liveSoldCount;
      const stockMap = { ...pb.liveStockByItemId };
      const newlyDispatched: DayTimelineEvent[] = [];
      const newLogs = [...pb.recentLog];

      while (idx < timeline.length && timeline[idx].hour <= nextHour) {
        const ev = timeline[idx];
        newlyDispatched.push(ev);
        if (ev.kind === 'buy' && ev.itemId && ev.price) {
          rev += ev.price;
          sold += 1;
          if (pack.engineType !== 'space' && stockMap[ev.itemId] !== undefined) {
            stockMap[ev.itemId] = Math.max(0, stockMap[ev.itemId] - 1);
          }
          soundEngine.playCoin();
          newLogs.unshift({
            id: ev.id,
            text: `${ev.isRegular ? '♥ ' : ev.wasAiDriven ? '📡 ' : ''}${ev.citizenName} → "${ev.itemName}" (+₩${ev.price.toLocaleString()})`,
            tone: ev.tone,
          });
        } else if (ev.kind === 'browse_leave') {
          newLogs.unshift({
            id: ev.id,
            text: `🚶 ${ev.citizenName}: "${ev.bubbleText}"`,
            tone: 'negative',
          });
        } else if (ev.kind === 'pass_ignored') {
          newLogs.unshift({
            id: ev.id,
            text: `👻 ${ev.citizenName}님이 가게 앞을 스쳐 지나갔습니다 ("${ev.bubbleText}")`,
            tone: 'neutral',
          });
        }
        idx += 1;
      }

      if (nextHour >= 21.5) {
        get().skipToCloseDay();
        return;
      }

      set({
        livePlayback: {
          ...pb,
          clockHour: nextHour,
          nextEventIdx: idx,
          liveRevenue: rev,
          liveSoldCount: sold,
          liveStockByItemId: stockMap,
          dispatchedEvents:
            newlyDispatched.length > 0
              ? [...pb.dispatchedEvents, ...newlyDispatched]
              : pb.dispatchedEvents,
          recentLog: newLogs.slice(0, 4),
        },
      });
    }, 100);
  },

  skipToCloseDay: () => {
    clearPlaybackTimer();
    const pb = get().livePlayback;
    if (!pb) return;
    persistState(pb.pendingNextState);
    if (pb.receipt.netProfit >= 0) soundEngine.playCoin();
    else soundEngine.playEventChime();
    set({
      state: pb.pendingNextState,
      isDayAnimating: false,
      livePlayback: null,
      lastReceipt: pb.receipt,
      selectedCurations: {},
      activeDrawer: 'none',
    });
  },

  closeReceiptModal: () => set({ lastReceipt: null }),

  chooseSocialEventOption: (choiceId) => {
    const cur = get().state;
    if (!cur) return;
    const cloned = cloneState(cur);
    const res = resolveSocialEvent(cloned, choiceId);
    if (!res.success) return;
    persistState(cloned);
    soundEngine.playEventChime();
    set({
      state: cloned,
      eventOutcomeToast: res.outcomeText ?? null,
    });
  },

  continueEndless: () => {
    const cur = get().state;
    if (!cur) return;
    const cloned = cloneState(cur);
    continueEndlessMode(cloned);
    persistState(cloned);
    soundEngine.playSuccessSparkle();
    set({
      state: cloned,
      toast: '🌟 무한 확장 모드 시작! 이제 기한 없이 프랜차이즈와 신업종을 마음껏 키워보세요.',
    });
  },
}));
