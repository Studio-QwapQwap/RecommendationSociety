import { useEffect } from 'react';
import { getSectorPackById } from './sim/sectors/index.ts';
import { useGameStore } from './store/gameStore.ts';
import { TitleScreen } from './ui/TitleScreen.tsx';
import { StartupWizard } from './ui/StartupWizard.tsx';
import { ShopCanvas } from './game/ShopCanvas.tsx';
import { OfficeComputerModal } from './ui/OfficeComputerModal.tsx';
import { CheckoutRegisterModal } from './ui/CheckoutRegisterModal.tsx';
import { GameModals } from './ui/GameModals.tsx';
import { CityMapModal } from './ui/CityMapModal.tsx';

function formatClock(hourFloat: number): string {
  const clamped = Math.max(9, Math.min(21.99, hourFloat));
  const h = Math.floor(clamped);
  const m = Math.floor((clamped - h) * 60);
  const mm = m < 30 ? '00' : '30';
  return `${String(h).padStart(2, '0')}:${mm}`;
}

export function App() {
  const screen = useGameStore((s) => s.screen);
  const state = useGameStore((s) => s.state);
  const officePcOpen = useGameStore((s) => s.officePcOpen);
  const openOfficePc = useGameStore((s) => s.openOfficePc);
  const checkoutRegisterOpen = useGameStore((s) => s.checkoutRegisterOpen);
  const setCheckoutRegisterOpen = useGameStore((s) => s.setCheckoutRegisterOpen);
  const activeConsult = useGameStore((s) => s.activeConsult);
  const cityMapOpen = useGameStore((s) => s.cityMapOpen);
  const setCityMapOpen = useGameStore((s) => s.setCityMapOpen);
  const lastReceipt = useGameStore((s) => s.lastReceipt);

  const carryingBoxId = useGameStore((s) => s.carryingBoxId);
  const nearbyPrompt = useGameStore((s) => s.nearbyPrompt);
  const setNearbyPrompt = useGameStore((s) => s.setNearbyPrompt);
  const buildTool = useGameStore((s) => s.buildTool);
  const setBuildTool = useGameStore((s) => s.setBuildTool);
  const handleFloorTileClick = useGameStore((s) => s.handleFloorTileClick);

  const pickupDeliveryBox = useGameStore((s) => s.pickupDeliveryBox);
  const stockCarriedBoxOnShelf = useGameStore((s) => s.stockCarriedBoxOnShelf);
  const autoStockAllBoxesByStaff = useGameStore((s) => s.autoStockAllBoxesByStaff);
  const triggerCustomerConsult = useGameStore((s) => s.triggerCustomerConsult);
  const enqueueCustomerAtCounter = useGameStore((s) => s.enqueueCustomerAtCounter);

  const isDayAnimating = useGameStore((s) => s.isDayAnimating);
  const livePlayback = useGameStore((s) => s.livePlayback);
  const simSpeed = useGameStore((s) => s.simSpeed);
  const cycleSimSpeed = useGameStore((s) => s.cycleSimSpeed);
  const openBusinessDay = useGameStore((s) => s.openBusinessDay);
  const skipToCloseDay = useGameStore((s) => s.skipToCloseDay);
  const soundMuted = useGameStore((s) => s.soundMuted);
  const toggleSoundMute = useGameStore((s) => s.toggleSoundMute);
  const bgmEnabled = useGameStore((s) => s.bgmEnabled);
  const toggleBgm = useGameStore((s) => s.toggleBgm);
  const toast = useGameStore((s) => s.toast);
  const eventOutcomeToast = useGameStore((s) => s.eventOutcomeToast);
  const clearToast = useGameStore((s) => s.clearToast);
  const goToTitle = useGameStore((s) => s.goToTitle);

  useEffect(() => {
    if (!toast && !eventOutcomeToast) return;
    const t = window.setTimeout(clearToast, 3400);
    return () => window.clearTimeout(t);
  }, [toast, eventOutcomeToast, clearToast]);

  // Global Game Hotkeys: [B] Build/Move Mode, [M] City Map, [Tab] Office PC, [Esc] Cancel Build Mode
  useEffect(() => {
    const onKeyDown = (e: KeyboardEvent) => {
      if (document.activeElement?.tagName === 'INPUT' || document.activeElement?.tagName === 'TEXTAREA') return;
      const st = useGameStore.getState();
      if (st.screen !== 'playing' || !st.state) return;

      if (e.code === 'Escape') {
        if (st.buildTool.mode !== 'none') {
          st.setBuildTool({ mode: 'none' });
        } else if (st.cityMapOpen) {
          st.setCityMapOpen(false);
        }
      } else if (e.code === 'KeyB' && !st.isDayAnimating && !st.officePcOpen && !st.checkoutRegisterOpen && !st.activeConsult) {
        e.preventDefault();
        st.setBuildTool(st.buildTool.mode === 'none' ? { mode: 'move' } : { mode: 'none' });
      } else if (e.code === 'KeyM' && !st.officePcOpen && !st.checkoutRegisterOpen && !st.activeConsult) {
        e.preventDefault();
        st.setCityMapOpen(!st.cityMapOpen);
      } else if (e.code === 'Tab' && !st.checkoutRegisterOpen && !st.activeConsult) {
        e.preventDefault();
        if (st.officePcOpen) st.closeOfficePc();
        else st.openOfficePc();
      }
    };
    window.addEventListener('keydown', onKeyDown);
    return () => window.removeEventListener('keydown', onKeyDown);
  }, []);

  if (screen === 'title') return <TitleScreen />;
  if (screen === 'wizard' || !state) return <StartupWizard />;

  const pack = getSectorPackById(state.sectorId);
  const primarySnap = state.marketSnapshots[pack.genrankPrimaryKey];
  const regularCount = state.citizens.filter((c) => c.isRegular).length;
  const weatherLabel =
    state.weather === 'rainy' ? '🌧 비' : state.weather === 'hype_storm' ? '⚡ 유행특보' : '☀ 맑음';
  const displayedCash = state.cash + (livePlayback?.liveRevenue ?? 0);
  const modalOpen = Boolean(
    officePcOpen ||
      checkoutRegisterOpen ||
      activeConsult ||
      cityMapOpen ||
      lastReceipt ||
      state.pendingEvent ||
      state.ending,
  );
  const carryingBox = carryingBoxId
    ? state.deliveryBoxes.find((b) => b.id === carryingBoxId) ?? null
    : null;

  return (
    <div className="game-shell">
      {(toast || eventOutcomeToast) && (
        <div className="toast-banner" role="status">
          {eventOutcomeToast || toast}
        </div>
      )}

      {/* Slim Floating Top Game HUD (No website sidebar!) */}
      <header className="top-hud">
        <div className="hud-group">
          <button type="button" className="btn-sm" onClick={goToTitle} title="타이틀로">
            🏠
          </button>
          <span className="hud-pill" data-testid="hud-day">
            Day {state.day}
            {state.settlementDay && !state.endlessContinued ? `/${state.settlementDay}` : ' (무한)'} ·{' '}
            {livePlayback ? `🕒 ${formatClock(livePlayback.clockHour)}` : '개장 준비'} · {weatherLabel}
          </span>
          <span className="hud-pill ai" data-testid="hud-trend-week" title="당일 고정 GenRank 시장 주차">
            📅 {state.activeEditionWeek}
          </span>
          <span className="hud-pill" data-testid="hud-cash">
            💰 ₩{displayedCash.toLocaleString()}
            {livePlayback && livePlayback.liveRevenue > 0 && (
              <span style={{ color: '#15803d', marginLeft: 4 }}>
                (+₩{livePlayback.liveRevenue.toLocaleString()})
              </span>
            )}
          </span>
          <span className="hud-pill">★{state.reputation.toFixed(1)} · 단골 {regularCount}</span>
        </div>

        <div className="hud-group">
          <span className="hud-pill ai" title="외부 AI 추천 가시성">
            📡 AI {state.aiVisibilityMeter}
          </span>
          <span className="hud-pill love" title="손님들의 진짜 단골 애정">
            ♥ 단골 {state.belovedMeter}
          </span>

          {!isDayAnimating ? (
            <>
              <button
                type="button"
                className={`btn-sm ${buildTool.mode !== 'none' ? 'active' : ''}`}
                onClick={() => setBuildTool(buildTool.mode === 'none' ? { mode: 'move' } : { mode: 'none' })}
                title="매장 바닥에서 매대·가구 직접 배치 [B]"
              >
                🛠️ {buildTool.mode !== 'none' ? '배치 종료 [B]' : '인테리어 [B]'}
              </button>
              <button
                type="button"
                className="btn-sm"
                onClick={() => openOfficePc('order')}
                title="사무실 PC 열기 [Tab]"
              >
                💻 PC [Tab]
              </button>
              <button
                type="button"
                className="btn-sm active"
                disabled={Boolean(state.pendingEvent) || Boolean(state.ending)}
                onClick={openBusinessDay}
              >
                ☀️ 영업 시작
              </button>
            </>
          ) : (
            <button type="button" className="btn-sm active" onClick={skipToCloseDay}>
              ⏩ 영업 마감
            </button>
          )}

          <button type="button" className="btn-sm" onClick={() => setCityMapOpen(true)} title="도시 지도 [M]">
            🗺️
          </button>
          <button type="button" className="btn-sm" onClick={cycleSimSpeed} title="영업 배속">
            {simSpeed}x
          </button>
          <button type="button" className={`btn-sm ${bgmEnabled ? 'active' : ''}`} onClick={toggleBgm} title="BGM 켜기/끄기">
            {bgmEnabled ? '🎵' : '🎶'}
          </button>
          <button type="button" className="btn-sm" onClick={toggleSoundMute} title="효과음 켜기/끄기">
            {soundMuted ? '🔇' : '🔊'}
          </button>
        </div>
      </header>

      {/* Full-Viewport Living 2D Top-Down Shop World */}
      <div className="game-stage-row">
        <div className="canvas-pane">
          <ShopCanvas
            state={state}
            pack={pack}
            isDayAnimating={isDayAnimating}
            livePlayback={livePlayback}
            simSpeed={simSpeed}
            buildTool={buildTool}
            carryingBoxId={carryingBoxId}
            modalOpen={modalOpen}
            onClickFloorTile={handleFloorTileClick}
            onOpenOfficePc={() => openOfficePc('order')}
            onPickupDeliveryBox={() => pickupDeliveryBox()}
            onStockCarriedBox={stockCarriedBoxOnShelf}
            onAutoStockByStaff={autoStockAllBoxesByStaff}
            onOpenCheckoutRegister={() => setCheckoutRegisterOpen(true)}
            onTriggerConsult={triggerCustomerConsult}
            onOpenBusinessDay={openBusinessDay}
            onCustomerArriveCounter={enqueueCustomerAtCounter}
            onNearbyPromptChange={setNearbyPrompt}
          />

          {/* Floating In-World Build Mode Toolbar */}
          {buildTool.mode !== 'none' && !isDayAnimating && (
            <div className="build-floating-bar">
              <strong style={{ fontSize: 12.5 }}>🛠️ 인테리어 배치 모드:</strong>
              <button
                type="button"
                className={`btn-sm ${buildTool.mode === 'move' ? 'active' : ''}`}
                onClick={() => setBuildTool({ mode: 'move' })}
              >
                ↔️ 위치 이동
              </button>
              <button
                type="button"
                className={`btn-sm ${buildTool.mode === 'remove' ? 'active' : ''}`}
                onClick={() => setBuildTool({ mode: 'remove' })}
              >
                🧹 철거
              </button>
              <button
                type="button"
                className="btn-sm"
                onClick={() => openOfficePc('decor')}
              >
                🪑 새 가구 구매
              </button>
              <button
                type="button"
                className="btn-sm"
                onClick={() => setBuildTool({ mode: 'none' })}
              >
                완료 [ESC]
              </button>
              <span style={{ fontSize: 11.5, color: '#fef3c7' }}>
                {buildTool.mode === 'move'
                  ? buildTool.movingObjectId
                    ? '이동할 빈 초록 타일을 클릭하세요!'
                    : '옮길 매대나 가구를 클릭하세요!'
                  : buildTool.mode === 'place'
                    ? '설치할 빈 초록 타일을 클릭하세요!'
                    : '철거할 가구를 클릭하세요!'}
              </span>
            </div>
          )}

          {/* Carrying Box Badge */}
          {carryingBox && (
            <div className="carry-indicator">
              📦 들고 있는 박스: <strong>{carryingBox.itemName} ({carryingBox.quantity}개)</strong> — 선반 앞에서 [E] 또는 선반 클릭으로 진열!
            </div>
          )}

          {/* Contextual [E] Proximity Interaction Chip */}
          {nearbyPrompt && !modalOpen && buildTool.mode === 'none' && (
            <div className="interact-chip">{nearbyPrompt}</div>
          )}

          {/* Quick Action Pills for Delivery Stocking, Customer Consult & Checkout */}
          <div className="live-action-stack">
            {!isDayAnimating && !carryingBox && state.deliveryBoxes.length > 0 && buildTool.mode === 'none' && (
              <button
                type="button"
                className="btn-primary"
                style={{ background: '#d97706', boxShadow: '0 8px 20px rgba(217, 119, 6, 0.35)' }}
                onClick={() => pickupDeliveryBox()}
              >
                📦 배송 박스 들기 ({state.deliveryBoxes.length}개) [E]
              </button>
            )}
            {!isDayAnimating && carryingBox && buildTool.mode === 'none' && (
              <button
                type="button"
                className="btn-primary"
                style={{ background: '#16a34a', boxShadow: '0 8px 20px rgba(22, 163, 74, 0.38)' }}
                onClick={stockCarriedBoxOnShelf}
              >
                ✅ 「{carryingBox.itemName}」 선반에 진열하기 (+{carryingBox.quantity}개) [E]
              </button>
            )}
            {livePlayback && livePlayback.consultReady && !activeConsult && !state.isUnmannedMode && (
              <button
                type="button"
                className="btn-cyan"
                style={{ boxShadow: '0 8px 24px rgba(2, 132, 199, 0.42)' }}
                onClick={triggerCustomerConsult}
              >
                💬 손님 상담 응대하기! [E]
              </button>
            )}
            {livePlayback && livePlayback.pendingCheckoutQueue.length > 0 && !state.isUnmannedMode && (
              <button
                type="button"
                className="btn-primary"
                style={{ background: '#16a34a', boxShadow: '0 8px 24px rgba(22, 163, 74, 0.42)' }}
                onClick={() => setCheckoutRegisterOpen(true)}
              >
                💳 바코드 계산대 열기 ({livePlayback.pendingCheckoutQueue.length}명 대기)
              </button>
            )}
          </div>

          {/* Bottom-Left Compact Live Shop Feed OR Controls Hint */}
          {livePlayback ? (
            <div className="live-feed-box">
              <div style={{ display: 'flex', justifyContent: 'space-between', marginBottom: 4, fontWeight: 800, color: '#fde68a' }}>
                <span>🕒 {formatClock(livePlayback.clockHour)} 영업 중</span>
                <span>판매 {livePlayback.liveSoldCount}건 · +₩{livePlayback.liveRevenue.toLocaleString()}</span>
              </div>
              <div style={{ display: 'flex', flexDirection: 'column', gap: 2 }}>
                {livePlayback.recentLog.slice(0, 3).map((lg) => (
                  <div
                    key={lg.id}
                    style={{
                      color: lg.tone === 'positive' ? '#bbf7d0' : lg.tone === 'negative' ? '#fecaca' : '#e7e5e4',
                      whiteSpace: 'nowrap',
                      overflow: 'hidden',
                      textOverflow: 'ellipsis',
                    }}
                  >
                    {lg.text}
                  </div>
                ))}
              </div>
            </div>
          ) : (
            <div className="controls-hint-chip">
              <strong>조작:</strong> [WASD/클릭] 이동 · [E] PC·박스·진열·문 · [B] 매대 배치
            </div>
          )}
        </div>
      </div>

      {/* Bottom Live Attribution & Locked Trend Ticker */}
      <footer className="bottom-ticker">
        <div className="ticker-badge">
          <span>📡 GenRank.com</span>
          <span>
            ({state.activeEditionWeek} · {primarySnap?.status === 'LIVE' ? 'LIVE' : 'TEST_SNAPSHOT'})
          </span>
        </div>
        <div style={{ overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }}>
          {state.activeHypeBanner}
        </div>
      </footer>

      <OfficeComputerModal pack={pack} />
      <CheckoutRegisterModal />
      <GameModals />
      {cityMapOpen && (
        <CityMapModal state={state} pack={pack} onClose={() => setCityMapOpen(false)} />
      )}
    </div>
  );
}
