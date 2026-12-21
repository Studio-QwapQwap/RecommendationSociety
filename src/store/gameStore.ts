import { create } from 'zustand';
import type {
  CustomerConsultPrompt,
  DailyReceipt,
  DayTimelineEvent,
  FloorThemeId,
  GameMode,
  GameState,
  GrowthBranchType,
  MarketMode,
  ShelfSlot,
  StartupType,
} from '../sim/types.ts';
import { getSectorPackById } from '../sim/sectors/index.ts';
import {
  applyFloorTheme,
  applyHistoricalWeekAtCursor,
  applyLiveGenRankSnapshot,
  assignShelfSlot,
  buildCustomerConsultPrompt,
  chooseGrowthBranch,
  continueEndlessMode,
  createDefaultShopLayout,
  createNewGame,
  hireStaffMember,
  movePlacedObject,
  orderDeliveryBox,
  placeNewTileObject,
  removePlacedDecor,
  resolveCustomerConsultChoice,
  resolveSocialEvent,
  runBusinessDay,
  setItemPrice,
  stockDeliveryBox,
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
export type OfficeAppTab = 'order' | 'price' | 'recipe' | 'market' | 'staff' | 'decor' | 'growth' | 'citizens';

export interface BuildToolSelection {
  mode: 'none' | 'place' | 'move' | 'remove';
  defId?: string;
  movingObjectId?: string;
}

export interface LiveDayPlayback {
  pendingNextState: GameState;
  receipt: DailyReceipt;
  clockHour: number; // 9.0 .. 21.0
  nextEventIdx: number;
  liveRevenue: number;
  liveSoldCount: number;
  manualCheckoutBonusCash: number;
  manualCheckedCount: number;
  pendingCheckoutQueue: DayTimelineEvent[];
  completedCheckoutIds: string[];
  liveStockByItemId: Record<string, number>;
  dispatchedEvents: DayTimelineEvent[];
  recentLog: Array<{ id: string; text: string; tone: 'positive' | 'neutral' | 'negative' }>;
  consultSpawned: boolean;
  consultReady: boolean;
}

const SAVE_KEY = 'recommendation_society_save_v2';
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
    // Ignore quota issues
  }
}

function loadPersistedState(): GameState | null {
  try {
    const raw = localStorage.getItem(SAVE_KEY) ?? localStorage.getItem('recommendation_society_save_v1');
    if (!raw) return null;
    const parsed = JSON.parse(raw) as GameState;
    if (!parsed || typeof parsed.sectorId !== 'string' || !Array.isArray(parsed.items)) return null;
    getSectorPackById(parsed.sectorId);
    // Migrate older saves seamlessly
    if (!parsed.layout || !Array.isArray(parsed.layout.objects)) {
      parsed.layout = createDefaultShopLayout(parsed.startupType ?? 'independent');
    }
    if (!Array.isArray(parsed.deliveryBoxes)) parsed.deliveryBoxes = [];
    if (!Array.isArray(parsed.staff)) parsed.staff = [];
    if (!parsed.marketMode) parsed.marketMode = 'historical_replay';
    if (typeof parsed.historicalWeekCursor !== 'number') parsed.historicalWeekCursor = 0;
    if (!parsed.activeEditionWeek) parsed.activeEditionWeek = '2026-12-20';
    if (!parsed.activeMethodologyVersion) parsed.activeMethodologyVersion = 'v7.2';
    if (typeof parsed.reservedOrderCount !== 'number') parsed.reservedOrderCount = 0;
    if (typeof parsed.trendLockedDay !== 'number') parsed.trendLockedDay = parsed.day;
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

  // Diegetic In-Game UI Modals (NO website sidebars!)
  officePcOpen: boolean;
  officePcTab: OfficeAppTab;
  checkoutRegisterOpen: boolean;
  activeConsult: CustomerConsultPrompt | null;
  cityMapOpen: boolean;
  lastReceipt: DailyReceipt | null;

  // Player physical interaction state in 2D top-down world
  carryingBoxId: string | null;
  nearbyPrompt: string | null;
  buildTool: BuildToolSelection;

  // Live day playback & audio
  isDayAnimating: boolean;
  livePlayback: LiveDayPlayback | null;
  simSpeed: 1 | 2 | 3;
  soundMuted: boolean;
  bgmEnabled: boolean;
  toast: string | null;
  eventOutcomeToast: string | null;
  syncingGenRank: boolean;
  hasSavedGame: boolean;

  goToTitle: () => void;
  goToWizard: () => void;
  resumeSavedGame: () => void;
  openOfficePc: (tab?: OfficeAppTab) => void;
  closeOfficePc: () => void;
  setOfficePcTab: (tab: OfficeAppTab) => void;
  setCheckoutRegisterOpen: (open: boolean) => void;
  setCityMapOpen: (open: boolean) => void;
  setNearbyPrompt: (prompt: string | null) => void;
  cycleSimSpeed: () => void;
  toggleSoundMute: () => void;
  toggleBgm: () => void;
  clearToast: () => void;

  startNewShop: (opts: {
    sectorId: string;
    startupType: StartupType;
    franchiseId?: string | null;
    mode: GameMode;
    marketMode: MarketMode;
    useTestMarketData?: boolean;
    startWeekIndex: number;
    shopName: string;
  }) => Promise<void>;

  syncLiveGenRank: (forceRefresh?: boolean) => Promise<void>;

  // Physical Delivery Boxes & Stocking (Supermarket Simulator loop!)
  orderBox: (itemId: string, qty: number) => void;
  pickupDeliveryBox: (boxId?: string) => void;
  stockCarriedBoxOnShelf: () => void;
  autoStockAllBoxesByStaff: () => void;

  // Shop Operations
  updateItemPrice: (itemId: string, price: number) => void;
  moveShelfSlot: (itemId: string, slot: ShelfSlot) => void;
  inspectItem: (itemId: string) => void;
  setIngredientTier: (ingredientId: string, tier: 1 | 2 | 3) => void;
  createSignatureRecipe: (baseId: string, accentId: string, styleId: string, name: string) => void;
  cleanSpaceFacility: () => void;
  buyEquipmentUpgrade: (equipId: string) => void;
  unlockSubCat: (subCatId: string) => void;
  pickGrowthBranch: (branch: GrowthBranchType, annexSectorId?: string) => void;
  hireStaff: (role: 'stocker' | 'cashier') => void;

  // Interactive Build/Decor Mode
  setBuildTool: (tool: BuildToolSelection) => void;
  handleFloorTileClick: (col: number, row: number) => void;
  selectFloorTheme: (themeId: FloorThemeId) => void;

  // Interactive Checkout Register & Customer Consultations
  enqueueCustomerAtCounter: (ev: DayTimelineEvent) => void;
  completeCheckoutForHead: (isManualBonus?: boolean) => void;
  triggerCustomerConsult: () => void;
  askConsultPurpose: () => void;
  chooseConsultAction: (choice: 'sell_ai' | 'recommend_hidden' | 'take_reservation') => void;
  closeConsult: () => void;

  // Day Progression
  openBusinessDay: () => void;
  skipToCloseDay: () => void;
  closeReceiptModal: () => void;
  chooseSocialEventOption: (choiceId: string) => void;
  continueEndless: () => void;
}

export const useGameStore = create<GameStore>((set, get) => ({
  screen: 'title',
  state: null,
  officePcOpen: false,
  officePcTab: 'order',
  checkoutRegisterOpen: false,
  activeConsult: null,
  cityMapOpen: false,
  lastReceipt: null,
  carryingBoxId: null,
  nearbyPrompt: null,
  buildTool: { mode: 'none' },
  isDayAnimating: false,
  livePlayback: null,
  simSpeed: 1,
  soundMuted: false,
  bgmEnabled: false,
  toast: null,
  eventOutcomeToast: null,
  syncingGenRank: false,
  hasSavedGame: Boolean(loadPersistedState()),

  goToTitle: () => {
    clearPlaybackTimer();
    set({
      screen: 'title',
      officePcOpen: false,
      checkoutRegisterOpen: false,
      activeConsult: null,
      isDayAnimating: false,
      livePlayback: null,
    });
  },
  goToWizard: () => {
    clearPlaybackTimer();
    set({
      screen: 'wizard',
      officePcOpen: false,
      checkoutRegisterOpen: false,
      activeConsult: null,
      isDayAnimating: false,
      livePlayback: null,
    });
  },
  resumeSavedGame: () => {
    const saved = loadPersistedState();
    if (!saved) return;
    // IMPORTANT: Never overwrite the locked same-day trend on reload/reopen!
    set({
      state: saved,
      screen: 'playing',
      officePcOpen: false,
      checkoutRegisterOpen: false,
      activeConsult: null,
      lastReceipt: null,
      livePlayback: null,
      isDayAnimating: false,
      carryingBoxId: null,
      toast: `"${saved.shopName}" Day ${saved.day} (${saved.activeEditionWeek} 트렌드 고정) 출근 완료!`,
    });
  },

  openOfficePc: (tab) => {
    soundEngine.playClick();
    set((s) => ({
      officePcOpen: true,
      officePcTab: tab ?? s.officePcTab,
      buildTool: { mode: 'none' },
    }));
  },
  closeOfficePc: () => set({ officePcOpen: false }),
  setOfficePcTab: (tab) => {
    soundEngine.playClick();
    set({ officePcTab: tab });
  },
  setCheckoutRegisterOpen: (open) => {
    soundEngine.playClick();
    set({ checkoutRegisterOpen: open });
  },
  setCityMapOpen: (open) => {
    soundEngine.playClick();
    set({ cityMapOpen: open });
  },
  setNearbyPrompt: (prompt) => set({ nearbyPrompt: prompt }),
  cycleSimSpeed: () =>
    set((s) => ({ simSpeed: s.simSpeed === 1 ? 2 : s.simSpeed === 2 ? 3 : 1 })),
  toggleSoundMute: () => set({ soundMuted: soundEngine.toggleMute() }),
  toggleBgm: () => set({ bgmEnabled: soundEngine.toggleBgm() }),
  clearToast: () => set({ toast: null, eventOutcomeToast: null }),

  startNewShop: async ({
    sectorId,
    startupType,
    franchiseId,
    mode,
    marketMode,
    useTestMarketData = true,
    startWeekIndex,
    shopName,
  }) => {
    clearPlaybackTimer();
    const pack = getSectorPackById(sectorId);
    const seed = Math.floor(Date.now() % 100000000);
    const nextState = createNewGame({
      seed,
      pack,
      mode,
      marketMode,
      useTestMarketData,
      startWeekIndex,
      startupType,
      franchiseId,
      shopName,
    });
    // If live API mode is chosen, unlock Day 1 temporarily so initial fetch can populate live history before locking
    if (!useTestMarketData) {
      nextState.trendLockedDay = 0;
    }
    persistState(nextState);
    set({
      state: nextState,
      screen: 'playing',
      officePcOpen: false,
      checkoutRegisterOpen: false,
      activeConsult: null,
      lastReceipt: null,
      livePlayback: null,
      isDayAnimating: false,
      carryingBoxId: null,
      buildTool: { mode: 'none' },
      hasSavedGame: true,
      toast: `🏪 "${nextState.shopName}" 개업! [WASD]로 이동하고 [E]로 PC·박스·문을 조작하세요!`,
    });

    if (!useTestMarketData) {
      await get().syncLiveGenRank(false);
    }
  },

  syncLiveGenRank: async (forceRefresh = false) => {
    const current = get().state;
    if (!current) return;
    // Strict Same-Day Trend Lock: NEVER mutate today's trend while open OR once today is locked!
    if (get().isDayAnimating) {
      set({ toast: '🔒 영업 중에는 당일 시장 트렌드가 변경되지 않습니다.' });
      return;
    }
    if (current.useTestMarketData && !forceRefresh) {
      return;
    }
    if (current.trendLockedDay === current.day) {
      if (forceRefresh) {
        set({
          toast: `🔒 Day ${current.day} (${current.activeEditionWeek}) 트렌드가 고정되어 있습니다. 다음 영업일에 반영됩니다.`,
        });
      }
      return;
    }

    const pack = getSectorPackById(current.sectorId);
    set({ syncingGenRank: true });
    try {
      const snap = await fetchSectorMarketSnapshot(pack, current.seed, forceRefresh);
      const latest = get().state;
      if (!latest || latest.sectorId !== pack.id || get().isDayAnimating || latest.trendLockedDay === latest.day) {
        set({ syncingGenRank: false });
        return;
      }
      const cloned = cloneState(latest);
      applyLiveGenRankSnapshot(cloned, pack, snap);
      if (cloned.marketMode === 'historical_replay' && snap.historyWeeks.length > 0) {
        cloned.historicalWeekCursor = Math.min(cloned.historicalWeekCursor, snap.historyWeeks.length - 1);
        applyHistoricalWeekAtCursor(cloned, pack);
      }
      cloned.trendLockedDay = cloned.day;
      persistState(cloned);
      if (snap.status === 'LIVE' || snap.status === 'CACHED') soundEngine.playAiPing();
      set({
        state: cloned,
        syncingGenRank: false,
        toast:
          snap.status === 'LIVE'
            ? `📡 GenRank.com 실데이터(${snap.historyWeeks.length}주 이력 포함) 동기화 & Day ${cloned.day} 고정 완료!`
            : forceRefresh
              ? '프록시 미연결 — 오프라인 기준 스냅샷으로 실행 중입니다.'
              : get().toast,
      });
    } catch {
      const latest = get().state;
      if (latest && latest.trendLockedDay !== latest.day) {
        const cloned = cloneState(latest);
        cloned.trendLockedDay = cloned.day;
        persistState(cloned);
        set({ state: cloned, syncingGenRank: false });
      } else {
        set({ syncingGenRank: false });
      }
    }
  },

  orderBox: (itemId, qty) => {
    const cur = get().state;
    if (!cur || get().isDayAnimating) return;
    const cloned = cloneState(cur);
    const res = orderDeliveryBox(cloned, itemId, qty);
    if (!res.success) {
      set({ toast: res.reason ?? '발주에 실패했습니다.' });
      return;
    }
    persistState(cloned);
    soundEngine.playBoxPickup();
    set({
      state: cloned,
      toast: `🚚 배송 도착! 매장 앞 배송 구역에 박스(${qty}개)가 놓였습니다. [E]로 들고 선반에 진열하세요!`,
    });
  },

  pickupDeliveryBox: (boxId) => {
    const cur = get().state;
    if (!cur) return;
    if (get().carryingBoxId) {
      set({ toast: '이미 박스를 들고 있습니다! 선반 앞에서 [E]를 눌러 먼저 진열하세요.' });
      return;
    }
    const target = boxId
      ? cur.deliveryBoxes.find((b) => b.id === boxId)
      : cur.deliveryBoxes[0];
    if (!target) {
      set({ toast: '배송 구역에 대기 중인 박스가 없습니다. 사무실 PC에서 발주해 보세요!' });
      return;
    }
    soundEngine.playBoxPickup();
    set({
      carryingBoxId: target.id,
      toast: `📦 "${target.itemName}" 박스(${target.quantity}개)를 들었습니다! 매장 선반 앞에서 [E]로 진열하세요.`,
    });
  },

  stockCarriedBoxOnShelf: () => {
    const cur = get().state;
    const boxId = get().carryingBoxId;
    if (!cur || !boxId) return;
    const cloned = cloneState(cur);
    const res = stockDeliveryBox(cloned, boxId);
    if (!res.success) {
      set({ carryingBoxId: null, toast: res.reason ?? '진열 실패' });
      return;
    }
    persistState(cloned);
    soundEngine.playShelfStock();
    set({
      state: cloned,
      carryingBoxId: null,
      toast: `✅ "${res.itemName}" +${res.quantity}개 검수 및 선반 진열 완료! (품질 ${res.quality}점)`,
    });
  },

  autoStockAllBoxesByStaff: () => {
    const cur = get().state;
    if (!cur || cur.deliveryBoxes.length === 0) return;
    const cloned = cloneState(cur);
    const first = cloned.deliveryBoxes[0];
    const res = stockDeliveryBox(cloned, first.id);
    if (!res.success) return;
    persistState(cloned);
    soundEngine.playShelfStock();
    set({
      state: cloned,
      toast: `👷 진열 직원이 "${res.itemName}" +${res.quantity}개를 선반에 입고했습니다!`,
    });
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
      set({ toast: '해당 진열 슬롯이 가득 찼습니다. 매대를 추가 설치하거나 다른 상품을 내려주세요.' });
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
      set({ toast: res.reason ?? '검수 실패' });
      return;
    }
    const item = cloned.items.find((i) => i.id === itemId);
    persistState(cloned);
    soundEngine.playClick();
    set({
      state: cloned,
      toast: `🔍 "${item?.nameKo}" 품질 검수 완료: ${Math.round((item?.trueQuality ?? 0) * 100)}점`,
    });
  },

  setIngredientTier: (ingredientId, tier) => {
    const cur = get().state;
    if (!cur || get().isDayAnimating) return;
    const cloned = cloneState(cur);
    cloned.ingredientTiers[ingredientId] = tier;
    persistState(cloned);
    soundEngine.playClick();
    set({ state: cloned, toast: `식자재 등급을 ${tier}단계로 설정했습니다.` });
  },

  createSignatureRecipe: (baseId, accentId, styleId, name) => {
    const cur = get().state;
    if (!cur || get().isDayAnimating) return;
    const pack = getSectorPackById(cur.sectorId);
    const cloned = cloneState(cur);
    const rng = createRng(cloned.seed + cloned.day * 37 + cloned.signatureRecipeCount * 13);
    const res = developSignatureRecipe(cloned, pack, baseId, accentId, styleId, name, rng);
    if (!res.success) {
      set({ toast: res.reason ?? '신메뉴 개발 실패' });
      return;
    }
    persistState(cloned);
    soundEngine.playSuccessSparkle();
    set({
      state: cloned,
      toast: `✨ 시그니처 "${res.newItem?.nameKo}" 출시 완료! (실제 품질 ${Math.round((res.newItem?.trueQuality ?? 0) * 100)}점)`,
    });
  },

  cleanSpaceFacility: () => {
    const cur = get().state;
    if (!cur || get().isDayAnimating) return;
    const cloned = cloneState(cur);
    const res = maintainSpaceFacility(cloned);
    if (!res.success) {
      set({ toast: res.reason ?? '시설 정비 실패' });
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
      set({ toast: res.reason ?? '업그레이드 실패' });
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
      set({ toast: res.reason ?? '코너 해금 실패' });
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
      set({ toast: res.reason ?? '성장 확장 실패' });
      return;
    }
    persistState(cloned);
    soundEngine.playSuccessSparkle();
    set({ state: cloned, toast: '🚀 사업 확장 완료! 상점이 새로운 단계로 도약했습니다.' });
  },

  hireStaff: (role) => {
    const cur = get().state;
    if (!cur || get().isDayAnimating) return;
    const cloned = cloneState(cur);
    const res = hireStaffMember(cloned, role);
    if (!res.success) {
      set({ toast: res.reason ?? '채용 실패' });
      return;
    }
    persistState(cloned);
    soundEngine.playSuccessSparkle();
    set({
      state: cloned,
      toast:
        role === 'cashier'
          ? `🧑‍💼 계산 직원 ${res.name} 채용 완료! 계산대에서 자동 스캔·결제를 돕습니다.`
          : `👷 진열 직원 ${res.name} 채용 완료! 배송 박스를 자동으로 입고합니다.`,
    });
  },

  setBuildTool: (tool) =>
    set({
      buildTool: tool,
      officePcOpen: tool.mode !== 'none' ? false : get().officePcOpen,
    }),

  handleFloorTileClick: (col, row) => {
    const cur = get().state;
    const tool = get().buildTool;
    if (!cur || get().isDayAnimating || tool.mode === 'none') return;
    const cloned = cloneState(cur);

    if (tool.mode === 'place' && tool.defId) {
      const res = placeNewTileObject(cloned, tool.defId, col, row);
      if (!res.success) {
        set({ toast: res.reason ?? '설치 불가 위치' });
        return;
      }
      persistState(cloned);
      soundEngine.playSuccessSparkle();
      set({ state: cloned, toast: `🛠️ 설치 완료! (-₩${res.cost.toLocaleString()})` });
      return;
    }

    if (tool.mode === 'move') {
      const existing = cloned.layout.objects.find((o) => o.col === col && o.row === row);
      if (!tool.movingObjectId) {
        if (!existing) {
          set({ toast: '이동할 가구·매대·계산대를 먼저 클릭하세요!' });
          return;
        }
        soundEngine.playClick();
        set({ buildTool: { mode: 'move', movingObjectId: existing.id }, toast: '이동할 빈 초록 타일을 클릭하세요!' });
        return;
      }
      const res = movePlacedObject(cloned, tool.movingObjectId, col, row);
      if (!res.success) {
        set({ toast: res.reason ?? '이동 불가' });
        return;
      }
      persistState(cloned);
      soundEngine.playClick();
      set({ state: cloned, buildTool: { mode: 'move', movingObjectId: undefined }, toast: '✅ 가구 이동 완료!' });
      return;
    }

    if (tool.mode === 'remove') {
      const existing = cloned.layout.objects.find((o) => o.col === col && o.row === row);
      if (!existing) return;
      const res = removePlacedDecor(cloned, existing.id);
      if (!res.success) {
        set({ toast: res.reason ?? '철거 불가' });
        return;
      }
      persistState(cloned);
      soundEngine.playClick();
      set({ state: cloned, toast: `🧹 철거 완료 (+₩${res.refund.toLocaleString()} 환급)` });
    }
  },

  selectFloorTheme: (themeId) => {
    const cur = get().state;
    if (!cur || get().isDayAnimating) return;
    const cloned = cloneState(cur);
    const res = applyFloorTheme(cloned, themeId);
    if (!res.success) {
      set({ toast: res.reason ?? '테마 변경 실패' });
      return;
    }
    persistState(cloned);
    soundEngine.playSuccessSparkle();
    set({ state: cloned, toast: '🎨 매장 바닥·벽지 인테리어 적용 완료!' });
  },

  enqueueCustomerAtCounter: (ev) => {
    const pb = get().livePlayback;
    if (!pb) return;
    if (pb.pendingCheckoutQueue.some((e) => e.id === ev.id) || pb.completedCheckoutIds.includes(ev.id)) return;
    set({
      livePlayback: {
        ...pb,
        pendingCheckoutQueue: [...pb.pendingCheckoutQueue, ev],
      },
    });
  },

  completeCheckoutForHead: (isManualBonus = true) => {
    const pb = get().livePlayback;
    const cur = get().state;
    if (!pb || !cur || pb.pendingCheckoutQueue.length === 0) return;
    const pack = getSectorPackById(cur.sectorId);
    const [head, ...rest] = pb.pendingCheckoutQueue;
    const tip = isManualBonus ? Math.max(500, Math.round((head.price ?? 5000) * 0.05)) : 0;
    const nextStockMap = { ...pb.liveStockByItemId };
    if (pack.engineType !== 'space' && head.itemId && nextStockMap[head.itemId] !== undefined) {
      nextStockMap[head.itemId] = Math.max(0, nextStockMap[head.itemId] - 1);
    }
    soundEngine.playCoin();
    set({
      checkoutRegisterOpen: rest.length > 0 ? get().checkoutRegisterOpen : false,
      livePlayback: {
        ...pb,
        pendingCheckoutQueue: rest,
        completedCheckoutIds: [...pb.completedCheckoutIds, head.id],
        liveStockByItemId: nextStockMap,
        liveRevenue: pb.liveRevenue + (head.price ?? 0) + tip,
        liveSoldCount: pb.liveSoldCount + 1,
        manualCheckoutBonusCash: pb.manualCheckoutBonusCash + tip,
        manualCheckedCount: pb.manualCheckedCount + (isManualBonus ? 1 : 0),
        recentLog: [
          {
            id: `chk-${head.id}`,
            text: isManualBonus
              ? `💳 바코드 결제 완료! ${head.citizenName} → "${head.itemName}" (-1재고 · +₩${((head.price ?? 0) + tip).toLocaleString()})`
              : `🧑‍💼 직원 결제: ${head.citizenName} → "${head.itemName}" (+₩${(head.price ?? 0).toLocaleString()})`,
            tone: 'positive' as const,
          },
          ...pb.recentLog,
        ].slice(0, 4),
      },
    });
  },

  triggerCustomerConsult: () => {
    const cur = get().state;
    const pb = get().livePlayback;
    if (!cur || get().activeConsult) return;
    const prompt = buildCustomerConsultPrompt(cur);
    if (!prompt) return;
    soundEngine.playEventChime();
    set({
      activeConsult: prompt,
      livePlayback: pb ? { ...pb, consultReady: false } : pb,
    });
  },

  askConsultPurpose: () => {
    const active = get().activeConsult;
    if (!active) return;
    soundEngine.playClick();
    set({ activeConsult: { ...active, purposeRevealed: true } });
  },

  chooseConsultAction: (choice) => {
    const cur = get().state;
    const active = get().activeConsult;
    const pb = get().livePlayback;
    if (!cur || !active) return;

    const targetState = pb ? cloneState(pb.pendingNextState) : cloneState(cur);
    const res = resolveCustomerConsultChoice(targetState, active, choice);
    soundEngine.playCoin();

    if (pb) {
      const nextStockMap = { ...pb.liveStockByItemId };
      if (res.soldItemId && nextStockMap[res.soldItemId] !== undefined) {
        nextStockMap[res.soldItemId] = Math.max(0, nextStockMap[res.soldItemId] - 1);
      }
      const nextReceipt = { ...pb.receipt };
      if (res.cashDelta > 0) {
        nextReceipt.buyers += 1;
        nextReceipt.grossRevenue += res.cashDelta;
        nextReceipt.netProfit += res.cashDelta;
        nextReceipt.endingCash = targetState.cash;
      }
      set({
        activeConsult: null,
        toast: res.outcomeText,
        livePlayback: {
          ...pb,
          pendingNextState: targetState,
          receipt: nextReceipt,
          liveStockByItemId: nextStockMap,
          liveRevenue: pb.liveRevenue + res.cashDelta,
          liveSoldCount: pb.liveSoldCount + (res.cashDelta > 0 ? 1 : 0),
          recentLog: [
            {
              id: `cns-${Date.now()}`,
              text: `💬 ${res.outcomeText}`,
              tone: (res.cashDelta > 0 ? 'positive' : 'neutral') as 'positive' | 'neutral' | 'negative',
            },
            ...pb.recentLog,
          ].slice(0, 4),
        },
      });
    } else {
      persistState(targetState);
      set({ state: targetState, activeConsult: null, toast: res.outcomeText });
    }
  },

  closeConsult: () => set({ activeConsult: null }),

  openBusinessDay: () => {
    const cur = get().state;
    if (!cur || get().isDayAnimating || cur.pendingEvent || cur.ending) return;

    const pack = getSectorPackById(cur.sectorId);
    const nextState = cloneState(cur);
    const receipt = runBusinessDay(nextState, pack);

    const liveStockByItemId: Record<string, number> = {};
    for (const it of cur.items) liveStockByItemId[it.id] = it.stock;

    const initialPlayback: LiveDayPlayback = {
      pendingNextState: nextState,
      receipt,
      clockHour: 9.0,
      nextEventIdx: 0,
      liveRevenue: 0,
      liveSoldCount: 0,
      manualCheckoutBonusCash: 0,
      manualCheckedCount: 0,
      pendingCheckoutQueue: [],
      completedCheckoutIds: [],
      liveStockByItemId,
      dispatchedEvents: [],
      recentLog: [
        {
          id: `open-${cur.day}`,
          text: `🔔 09:00 "${cur.shopName}" 개점! (${cur.activeEditionWeek} 시장 데이터 반영)`,
          tone: 'neutral',
        },
      ],
      consultSpawned: false,
      consultReady: false,
    };

    soundEngine.playDoorBell();
    set({
      isDayAnimating: true,
      livePlayback: initialPlayback,
      officePcOpen: false,
      buildTool: { mode: 'none' },
    });

    clearPlaybackTimer();
    playbackTimerId = window.setInterval(() => {
      const store = get();
      const pb = store.livePlayback;
      if (!pb) {
        clearPlaybackTimer();
        return;
      }

      // Pause clock smoothly while player is inside the Barcode Checkout Register or Customer Consultation Dialogue!
      if (store.checkoutRegisterOpen || store.activeConsult) return;

      const hasCashier = Boolean(store.state?.staff.some((s) => s.role === 'cashier')) || Boolean(store.state?.isUnmannedMode);
      const stepHours = 0.032 * store.simSpeed;
      const nextHour = pb.clockHour + stepHours;
      const timeline = pb.receipt.timeline;

      let idx = pb.nextEventIdx;
      let rev = pb.liveRevenue;
      let sold = pb.liveSoldCount;
      const stockMap = { ...pb.liveStockByItemId };
      const newlyDispatched: DayTimelineEvent[] = [];
      const newLogs = [...pb.recentLog];
      let nextQueue = [...pb.pendingCheckoutQueue];

      while (idx < timeline.length && timeline[idx].hour <= nextHour) {
        const ev = timeline[idx];
        newlyDispatched.push(ev);
        if (ev.kind === 'buy' && ev.itemId && ev.price) {
          soundEngine.playDoorBell();
          if (hasCashier) {
            if (pack.engineType !== 'space' && stockMap[ev.itemId] !== undefined) {
              stockMap[ev.itemId] = Math.max(0, stockMap[ev.itemId] - 1);
            }
            rev += ev.price;
            sold += 1;
            soundEngine.playBarcodeBeep();
            newLogs.unshift({
              id: ev.id,
              text: `🧑‍💼 자동 결제: ${ev.citizenName} → "${ev.itemName}" (+₩${ev.price.toLocaleString()})`,
              tone: ev.tone,
            });
          } else {
            newLogs.unshift({
              id: ev.id,
              text: `🛒 ${ev.citizenName}님이 "${ev.itemName}"을(를) 들고 계산대로 이동 중!`,
              tone: 'neutral',
            });
          }
        } else if (ev.kind === 'browse_leave') {
          newLogs.unshift({ id: ev.id, text: `🚶 ${ev.citizenName}: "${ev.bubbleText}"`, tone: 'negative' });
        } else if (ev.kind === 'pass_ignored') {
          newLogs.unshift({ id: ev.id, text: `👻 ${ev.citizenName}: "${ev.bubbleText}"`, tone: 'neutral' });
        }
        idx += 1;
      }

      // Ensure dispatched buying shoppers reliably step up to the checkout counter even if rAF is throttled!
      const allDispatched = newlyDispatched.length > 0 ? [...pb.dispatchedEvents, ...newlyDispatched] : pb.dispatchedEvents;
      if (!hasCashier) {
        for (const ev of allDispatched) {
          if (
            ev.kind === 'buy' &&
            nextHour >= ev.hour + 0.35 &&
            !pb.completedCheckoutIds.includes(ev.id) &&
            !nextQueue.some((q) => q.id === ev.id)
          ) {
            nextQueue.push(ev);
          }
        }
      }

      // Around 10:15, trigger an interactive Discounty-style Customer Consultation inside the shop!
      let consultSpawned = pb.consultSpawned;
      let consultReady = pb.consultReady;
      if (!consultSpawned && nextHour >= 10.2 && !store.state?.isUnmannedMode) {
        consultSpawned = true;
        consultReady = true;
        soundEngine.playEventChime();
        newLogs.unshift({
          id: `consult-ready-${cur.day}`,
          text: '💬 손님이 매장에서 상담을 요청하고 있습니다! 다가가서 [E]로 대화하세요!',
          tone: 'positive',
        });
      }

      // Never auto-close while customers are still waiting at the checkout counter!
      if (nextHour >= 21.0 && nextQueue.length > 0) {
        set({
          livePlayback: {
            ...pb,
            clockHour: 21.0,
            nextEventIdx: idx,
            liveRevenue: rev,
            liveSoldCount: sold,
            liveStockByItemId: stockMap,
            pendingCheckoutQueue: nextQueue,
            dispatchedEvents: allDispatched,
            recentLog: newLogs.slice(0, 4),
            consultSpawned,
            consultReady,
          },
        });
        return;
      }

      if (nextHour >= 22.0) {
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
          pendingCheckoutQueue: nextQueue,
          dispatchedEvents: allDispatched,
          recentLog: newLogs.slice(0, 4),
          consultSpawned,
          consultReady,
        },
      });
    }, 100);
  },

  skipToCloseDay: () => {
    clearPlaybackTimer();
    const pb = get().livePlayback;
    if (!pb) return;
    const finalState = pb.pendingNextState;
    const finalReceipt = { ...pb.receipt };
    if (pb.manualCheckoutBonusCash > 0) {
      finalState.cash += pb.manualCheckoutBonusCash;
      finalState.trustOrientation = Math.min(100, finalState.trustOrientation + Math.min(8, pb.manualCheckedCount));
      finalReceipt.grossRevenue += pb.manualCheckoutBonusCash;
      finalReceipt.netProfit += pb.manualCheckoutBonusCash;
      finalReceipt.endingCash = finalState.cash;
    }
    persistState(finalState);
    if (finalReceipt.netProfit >= 0) soundEngine.playCoin();
    else soundEngine.playEventChime();
    set({
      state: finalState,
      isDayAnimating: false,
      livePlayback: null,
      checkoutRegisterOpen: false,
      activeConsult: null,
      lastReceipt: finalReceipt,
      officePcOpen: false,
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
    set({ state: cloned, eventOutcomeToast: res.outcomeText ?? null });
  },

  continueEndless: () => {
    const cur = get().state;
    if (!cur) return;
    const cloned = cloneState(cur);
    continueEndlessMode(cloned);
    persistState(cloned);
    soundEngine.playSuccessSparkle();
    set({ state: cloned, toast: '🌟 무한 확장 모드! 계속해서 나만의 상권을 넓혀가세요.' });
  },
}));
