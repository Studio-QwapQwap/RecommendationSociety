import { useEffect } from 'react';
import { getSectorPackById } from './sim/sectors/index.ts';
import { useGameStore } from './store/gameStore.ts';
import { TitleScreen } from './ui/TitleScreen.tsx';
import { StartupWizard } from './ui/StartupWizard.tsx';
import { ShopCanvas } from './game/ShopCanvas.tsx';
import { ActionDrawer } from './ui/ActionDrawer.tsx';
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
  const activeDrawer = useGameStore((s) => s.activeDrawer);
  const setDrawer = useGameStore((s) => s.setDrawer);
  const isDayAnimating = useGameStore((s) => s.isDayAnimating);
  const livePlayback = useGameStore((s) => s.livePlayback);
  const simSpeed = useGameStore((s) => s.simSpeed);
  const cycleSimSpeed = useGameStore((s) => s.cycleSimSpeed);
  const manualCheckoutEnabled = useGameStore((s) => s.manualCheckoutEnabled);
  const toggleManualCheckout = useGameStore((s) => s.toggleManualCheckout);
  const buildTool = useGameStore((s) => s.buildTool);
  const handleFloorTileClick = useGameStore((s) => s.handleFloorTileClick);
  const enqueueCustomerAtCounter = useGameStore((s) => s.enqueueCustomerAtCounter);
  const ringUpNextCustomer = useGameStore((s) => s.ringUpNextCustomer);
  const openBusinessDay = useGameStore((s) => s.openBusinessDay);
  const skipToCloseDay = useGameStore((s) => s.skipToCloseDay);
  const setCurationModalOpen = useGameStore((s) => s.setCurationModalOpen);
  const cityMapOpen = useGameStore((s) => s.cityMapOpen);
  const setCityMapOpen = useGameStore((s) => s.setCityMapOpen);
  const tutorialDismissed = useGameStore((s) => s.tutorialDismissed);
  const dismissTutorial = useGameStore((s) => s.dismissTutorial);
  const soundMuted = useGameStore((s) => s.soundMuted);
  const toggleSoundMute = useGameStore((s) => s.toggleSoundMute);
  const toast = useGameStore((s) => s.toast);
  const eventOutcomeToast = useGameStore((s) => s.eventOutcomeToast);
  const clearToast = useGameStore((s) => s.clearToast);
  const goToTitle = useGameStore((s) => s.goToTitle);

  useEffect(() => {
    if (!toast && !eventOutcomeToast) return;
    const t = window.setTimeout(clearToast, 3400);
    return () => window.clearTimeout(t);
  }, [toast, eventOutcomeToast, clearToast]);

  // Spacebar shortcut for tactile manual checkout during live business hours!
  useEffect(() => {
    const onKeyDown = (e: KeyboardEvent) => {
      if (e.code !== 'Space') return;
      if (document.activeElement?.tagName === 'INPUT' || document.activeElement?.tagName === 'TEXTAREA') return;
      const pb = useGameStore.getState().livePlayback;
      if (pb && pb.pendingCheckoutQueue.length > 0) {
        e.preventDefault();
        useGameStore.getState().ringUpNextCustomer();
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

  return (
    <div className="game-shell">
      {(toast || eventOutcomeToast) && (
        <div className="toast-banner" role="status">
          {eventOutcomeToast || toast}
        </div>
      )}

      {/* Top Compact HUD with Live Clock + Dual Thematic Gauges ("추천받는 정도" vs "사랑받는 정도") */}
      <header className="top-hud">
        <div className="hud-group">
          <button type="button" className="btn-sm" onClick={goToTitle} title="타이틀로">
            🏠
          </button>
          <span className="hud-pill">
            Day {state.day}
            {state.settlementDay && !state.endlessContinued ? `/${state.settlementDay}` : ' (무한)'} ·{' '}
            {livePlayback ? `🕒 ${formatClock(livePlayback.clockHour)}` : '개장 준비'} · {weatherLabel}
          </span>
          <span className="hud-pill">
            💰 ₩{displayedCash.toLocaleString()}
            {livePlayback && livePlayback.liveRevenue > 0 && (
              <span style={{ color: '#15803d', marginLeft: 4 }}>
                (+₩{livePlayback.liveRevenue.toLocaleString()} / {livePlayback.liveSoldCount}건)
              </span>
            )}
          </span>
          <span className="hud-pill">★{state.reputation.toFixed(1)} · 단골 {regularCount}명</span>
          <span className="hud-pill">⚡ AP {state.actionPoints}/{state.maxActionPoints}</span>
        </div>

        <div className="hud-group">
          <span className="hud-pill ai" title="외부 AI 추천 순위 및 프랜차이즈 노출도">
            📡 AI 가시성 {state.aiVisibilityMeter}
          </span>
          <span className="hud-pill love" title="손님들의 진짜 신뢰·단골·입소문 온도">
            ♥ 단골 애정 {state.belovedMeter}
          </span>
          <span className="hud-pill" title="도시 상권의 다양성 유지 수준">
            🌿 도시 다양성 {state.cityDiversityIndex}
          </span>
          <button type="button" className="btn-sm" onClick={() => setCityMapOpen(true)}>
            🗺️ 지도
          </button>
          {!state.isUnmannedMode && (
            <button
              type="button"
              className={`btn-sm ${manualCheckoutEnabled ? 'active' : ''}`}
              onClick={toggleManualCheckout}
              title="직접 계산 시 손님 친절 보너스 획득!"
            >
              {manualCheckoutEnabled ? '💳 직접계산' : '🤖 자동계산'}
            </button>
          )}
          <button type="button" className="btn-sm" onClick={cycleSimSpeed} title="영업 배속 전환">
            {simSpeed}x
          </button>
          <button type="button" className="btn-sm" onClick={toggleSoundMute} title="효과음 켜기/끄기">
            {soundMuted ? '🔇' : '🔊'}
          </button>
        </div>
      </header>

      {/* Center: 75%+ Living 2.5D Diorama Shop Canvas + Compact Right Tool Dock */}
      <div className="game-stage-row">
        <div className="canvas-pane">
          <ShopCanvas
            state={state}
            pack={pack}
            isDayAnimating={isDayAnimating}
            livePlayback={livePlayback}
            simSpeed={simSpeed}
            buildTool={buildTool}
            manualCheckoutEnabled={manualCheckoutEnabled}
            onClickFloorTile={handleFloorTileClick}
            onClickCurationHint={() => setCurationModalOpen(true)}
            onCustomerArriveCounter={enqueueCustomerAtCounter}
            onClickCheckoutCounter={ringUpNextCustomer}
          />

          {/* Tactile Manual Checkout Action Button when customers wait at register! */}
          {livePlayback && livePlayback.pendingCheckoutQueue.length > 0 && manualCheckoutEnabled && !state.isUnmannedMode && (
            <button
              type="button"
              className="btn-primary"
              onClick={ringUpNextCustomer}
              style={{
                position: 'absolute',
                right: 16,
                bottom: 14,
                background: '#16a34a',
                zIndex: 22,
                boxShadow: '0 8px 24px rgba(22, 163, 74, 0.42)',
              }}
            >
              💳 손님 계산하기! ({livePlayback.pendingCheckoutQueue.length}명 대기 · Space)
            </button>
          )}

          {/* Live Sales Event Feed during Open Hours (bottom-left compact glass card) */}
          {livePlayback && (
            <div
              style={{
                position: 'absolute',
                left: 12,
                bottom: 12,
                width: 'min(330px, calc(100% - 24px))',
                background: 'rgba(28, 25, 23, 0.84)',
                color: '#f5f5f4',
                borderRadius: 12,
                padding: '9px 12px',
                fontSize: 11.5,
                boxShadow: '0 8px 24px rgba(0,0,0,0.25)',
                zIndex: 18,
                pointerEvents: 'none',
              }}
            >
              <div style={{ display: 'flex', justifyContent: 'space-between', marginBottom: 5, fontWeight: 800, color: '#fde68a' }}>
                <span>🕒 {formatClock(livePlayback.clockHour)} 실시간 영업 중</span>
                <span>판매 {livePlayback.liveSoldCount}건 · +₩{livePlayback.liveRevenue.toLocaleString()}</span>
              </div>
              <div style={{ display: 'flex', flexDirection: 'column', gap: 3 }}>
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
          )}

          {state.day <= 2 && !tutorialDismissed && !isDayAnimating && (
            <div
              style={{
                position: 'absolute',
                left: 12,
                bottom: 12,
                maxWidth: 360,
                background: 'rgba(255, 253, 249, 0.94)',
                border: '1.5px solid #d96b43',
                borderRadius: 12,
                padding: '10px 12px',
                fontSize: 12,
                boxShadow: '0 6px 18px rgba(0,0,0,0.12)',
                zIndex: 18,
              }}
            >
              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 4 }}>
                <strong style={{ color: '#b8522d' }}>💡 첫 영업 가이드</strong>
                <button type="button" className="btn-sm" onClick={dismissTutorial} style={{ padding: '2px 6px' }}>
                  닫기
                </button>
              </div>
              <div style={{ color: '#44403c', lineHeight: 1.5 }}>
                ① 우측 <strong>[발주·진열]</strong>에서 매대 상품과 가격을 확인하고{pack.engineType === 'kitchen' && state.startupType === 'independent' ? ', [✨ 신메뉴]를 개발해 보세요!' : ' 보세요.'}
                <br />
                ② <strong>[☀️ 영업 시작]</strong>을 누르면 09:00~21:00 동안 손님들이 실제 매대에서 물건을 고르고 계산대로 와서 결제합니다!
              </div>
            </div>
          )}
        </div>

        <ActionDrawer
          tab={activeDrawer}
          state={state}
          pack={pack}
          onClose={() => setDrawer('none')}
        />

        <nav className="tool-dock" aria-label="상점 경영 도구">
          <button
            type="button"
            className={`dock-btn ${activeDrawer === 'stock' ? 'active' : ''}`}
            disabled={isDayAnimating}
            onClick={() => setDrawer('stock')}
          >
            <span className="icon">{pack.engineType === 'space' ? '🎫' : '📦'}</span>
            <span>{pack.engineType === 'space' ? '이용권' : '발주·진열'}</span>
          </button>

          <button
            type="button"
            className={`dock-btn ${activeDrawer === 'decor' ? 'active' : ''}`}
            disabled={isDayAnimating}
            onClick={() => setDrawer('decor')}
          >
            <span className="icon">🛠️</span>
            <span>꾸미기</span>
          </button>

          {pack.engineType === 'kitchen' && (
            <button
              type="button"
              className={`dock-btn ${activeDrawer === 'recipe' ? 'active' : ''}`}
              disabled={isDayAnimating}
              onClick={() => setDrawer('recipe')}
            >
              <span className="icon">✨</span>
              <span>신메뉴</span>
            </button>
          )}

          <button
            type="button"
            className={`dock-btn ${activeDrawer === 'facility' ? 'active' : ''}`}
            disabled={isDayAnimating}
            onClick={() => setDrawer('facility')}
          >
            <span className="icon">⚙️</span>
            <span>설비·확장</span>
          </button>

          <button
            type="button"
            className={`dock-btn ${activeDrawer === 'market' ? 'active' : ''}`}
            onClick={() => setDrawer('market')}
          >
            <span className="icon">📰</span>
            <span>시장·AI</span>
          </button>

          <button
            type="button"
            className={`dock-btn ${activeDrawer === 'citizens' ? 'active' : ''}`}
            onClick={() => setDrawer('citizens')}
          >
            <span className="icon">📒</span>
            <span>단골수첩</span>
          </button>

          {!state.isUnmannedMode && (
            <button
              type="button"
              className="dock-btn"
              disabled={isDayAnimating}
              onClick={() => setCurationModalOpen(true)}
            >
              <span className="icon">💬</span>
              <span>추천({state.curationQueue.length})</span>
            </button>
          )}

          {isDayAnimating ? (
            <button
              type="button"
              className="dock-btn open-day"
              onClick={skipToCloseDay}
              title="영업 마감 정산으로 바로 이동"
            >
              <span className="icon">⏩</span>
              <span>바로 마감</span>
            </button>
          ) : (
            <button
              type="button"
              className="dock-btn open-day"
              disabled={Boolean(state.pendingEvent) || Boolean(state.ending)}
              onClick={() => openBusinessDay(false)}
            >
              <span className="icon">☀️</span>
              <span>영업 시작</span>
            </button>
          )}
        </nav>
      </div>

      {/* Bottom Live Attribution & Hype Ticker */}
      <footer className="bottom-ticker">
        <div className="ticker-badge">
          <span>📡 GenRank.com</span>
          <span>({primarySnap?.weekStart ?? '2026-12-20'} · {primarySnap?.status ?? 'SIMULATION_FALLBACK'})</span>
        </div>
        <div style={{ overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }}>
          {state.activeHypeBanner}
        </div>
      </footer>

      <GameModals />
      {cityMapOpen && (
        <CityMapModal state={state} pack={pack} onClose={() => setCityMapOpen(false)} />
      )}
    </div>
  );
}
