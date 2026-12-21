import { useEffect } from 'react';
import { getSectorPackById } from './sim/sectors/index.ts';
import { useGameStore } from './store/gameStore.ts';
import { TitleScreen } from './ui/TitleScreen.tsx';
import { StartupWizard } from './ui/StartupWizard.tsx';
import { ShopCanvas } from './game/ShopCanvas.tsx';
import { ActionDrawer } from './ui/ActionDrawer.tsx';
import { GameModals } from './ui/GameModals.tsx';
import { CityMapModal } from './ui/CityMapModal.tsx';

export function App() {
  const screen = useGameStore((s) => s.screen);
  const state = useGameStore((s) => s.state);
  const activeDrawer = useGameStore((s) => s.activeDrawer);
  const setDrawer = useGameStore((s) => s.setDrawer);
  const isDayAnimating = useGameStore((s) => s.isDayAnimating);
  const simSpeed = useGameStore((s) => s.simSpeed);
  const setSimSpeed = useGameStore((s) => s.setSimSpeed);
  const openBusinessDay = useGameStore((s) => s.openBusinessDay);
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

  if (screen === 'title') return <TitleScreen />;
  if (screen === 'wizard' || !state) return <StartupWizard />;

  const pack = getSectorPackById(state.sectorId);
  const primarySnap = state.marketSnapshots[pack.genrankPrimaryKey];
  const regularCount = state.citizens.filter((c) => c.isRegular).length;
  const weatherLabel =
    state.weather === 'rainy' ? '🌧 비' : state.weather === 'hype_storm' ? '⚡ 유행특보' : '☀ 맑음';

  return (
    <div className="game-shell">
      {(toast || eventOutcomeToast) && (
        <div className="toast-banner" role="status">
          {eventOutcomeToast || toast}
        </div>
      )}

      {/* Top Compact HUD with Dual Thematic Gauges ("추천받는 정도" vs "사랑받는 정도") */}
      <header className="top-hud">
        <div className="hud-group">
          <button type="button" className="btn-sm" onClick={goToTitle} title="타이틀로">
            🏠
          </button>
          <span className="hud-pill">
            Day {state.day}
            {state.settlementDay && !state.endlessContinued ? `/${state.settlementDay}` : ' (무한)'} · {weatherLabel}
          </span>
          <span className="hud-pill">💰 ₩{state.cash.toLocaleString()}</span>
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
          <button
            type="button"
            className="btn-sm"
            onClick={() => setSimSpeed(simSpeed === 1 ? 2 : 1)}
          >
            {simSpeed}x
          </button>
          <button type="button" className="btn-sm" onClick={toggleSoundMute} title="효과음 켜기/끄기">
            {soundMuted ? '🔇' : '🔊'}
          </button>
        </div>
      </header>

      {/* Center: 75%+ Living PixiJS 2D Street & Shop Canvas + Compact Right Tool Dock */}
      <div className="game-stage-row">
        <div className="canvas-pane">
          <ShopCanvas
            state={state}
            pack={pack}
            isDayAnimating={isDayAnimating}
            simSpeed={simSpeed}
            onClickCurationHint={() => setCurationModalOpen(true)}
          />
          {state.day <= 2 && !tutorialDismissed && !isDayAnimating && (
            <div
              style={{
                position: 'absolute',
                left: 12,
                bottom: 62,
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
                ① 우측 <strong>[발주·진열]</strong>에서 쇼윈도·가격을 정하고{pack.engineType === 'kitchen' && state.startupType === 'independent' ? ', [✨ 신메뉴]로 시그니처 메뉴를 만들어 보세요!' : ' 보세요.'}
                <br />
                ② 준비가 끝나면 <strong>[☀️ 영업 시작]</strong>을 눌러 거리 손님들의 반응을 지켜보세요!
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
            onClick={() => setDrawer('stock')}
          >
            <span className="icon">{pack.engineType === 'space' ? '🎫' : '📦'}</span>
            <span>{pack.engineType === 'space' ? '이용권' : '발주·진열'}</span>
          </button>

          {pack.engineType === 'kitchen' && (
            <button
              type="button"
              className={`dock-btn ${activeDrawer === 'recipe' ? 'active' : ''}`}
              onClick={() => setDrawer('recipe')}
            >
              <span className="icon">✨</span>
              <span>신메뉴</span>
            </button>
          )}

          <button
            type="button"
            className={`dock-btn ${activeDrawer === 'facility' ? 'active' : ''}`}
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
              onClick={() => setCurationModalOpen(true)}
            >
              <span className="icon">💬</span>
              <span>추천({state.curationQueue.length})</span>
            </button>
          )}

          <button
            type="button"
            className="dock-btn open-day"
            disabled={isDayAnimating || Boolean(state.pendingEvent) || Boolean(state.ending)}
            onClick={() => openBusinessDay(false)}
          >
            <span className="icon">{isDayAnimating ? '⏳' : '☀️'}</span>
            <span>{isDayAnimating ? '영업 중' : '영업 시작'}</span>
          </button>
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
