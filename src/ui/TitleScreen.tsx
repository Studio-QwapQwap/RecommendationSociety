import { useGameStore } from '../store/gameStore.ts';

export function TitleScreen() {
  const goToWizard = useGameStore((s) => s.goToWizard);
  const resumeSavedGame = useGameStore((s) => s.resumeSavedGame);
  const hasSavedGame = useGameStore((s) => s.hasSavedGame);

  return (
    <div className="title-screen">
      <div className="title-card">
        <div className="title-eyebrow">
          <span>📡 Powered by GenRank.com API v2</span>
          <span>·</span>
          <span>Studio QwapQwap</span>
        </div>

        <h1 className="title-h1">추천사회</h1>
        <p className="title-sub">
          AI에게 추천받지 못하면 존재하기조차 어려워지는 도시 — 추천받는 것과 사랑받는 것은 같을까?
        </p>

        <div className="prologue-grid">
          <div className="prologue-beat">
            <strong>01. 하이퍼 트렌드의 거리</strong>
            사람들이 점심 메뉴부터 키보드, 헬스장까지 AI 추천 1위만 따라가는 가까운 미래. 유행은 빠바바바박 떴다가 며칠 만에 훅 식어 버립니다.
          </div>
          <div className="prologue-beat">
            <strong>02. 29개 업종 × 창업의 갈림길</strong>
            치킨집, 카페, 전자기기, 다이소형 생활마트, 무인 아이스크림, 헬스장까지. AI 1위 프랜차이즈로 시작할까, 무명 개인 브랜드로 신메뉴를 만들까?
          </div>
          <div className="prologue-beat">
            <strong>03. 현실 데이터가 움직이는 경제</strong>
            GenRank.com의 실제 AI 추천 지수가 도시의 초기 주목도와 유행을 흔들고, 손님들은 기억과 입소문으로 진짜 사랑받는 가게를 가려냅니다.
          </div>
        </div>

        <div className="title-actions">
          <button type="button" className="btn-primary" onClick={goToWizard}>
            🏪 새 상점 창업하기 (29개 업종)
          </button>
          {hasSavedGame && (
            <button type="button" className="btn-secondary" onClick={resumeSavedGame}>
              ▶ 기존 상점 이어하기
            </button>
          )}
        </div>

        <p style={{ marginTop: 20, marginBottom: 0, fontSize: 12, color: '#78716c' }}>
          로그인 없이 즉시 플레이 가능 · 브라우저 자동 저장 · 출처 표기: GenRank.com (실제 데이터와 오프라인 시뮬레이션 데이터 명확 구분)
        </p>
      </div>
    </div>
  );
}
