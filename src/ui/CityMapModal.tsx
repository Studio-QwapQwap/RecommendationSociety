import type { GameState, SectorPack } from '../sim/types.ts';

interface CityMapModalProps {
  state: GameState;
  pack: SectorPack;
  onClose: () => void;
}

const INDIE_NEIGHBORS = [
  { name: '해질녘 독립서점', desc: '주인장이 직접 쓴 띠지로 유명한 작은 책방' },
  { name: '골목 수제 가죽공방', desc: 'AI 검색엔 안 뜨지만 단골이 끊이지 않는 공방' },
  { name: '할머니 화원 & 차실', desc: '계절마다 꽃향이 바뀌는 20년 된 동네 화원' },
  { name: '필름 현상 사진관', desc: '느린 취향을 사랑하는 사람들이 모이는 공간' },
];

export function CityMapModal({ state, pack, onClose }: CityMapModalProps) {
  const indieSurvivors = Math.round((state.cityDiversityIndex / 100) * INDIE_NEIGHBORS.length);

  return (
    <div className="modal-backdrop">
      <div className="modal-card" style={{ maxWidth: 620 }}>
        <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 12 }}>
          <div>
            <span className="tag-chip ai">🗺️ 네오-세이렌 상권 지도</span>
            <h2 style={{ margin: '4px 0 0', fontSize: 20 }}>도시 다양성과 상권 변화</h2>
          </div>
          <button type="button" className="btn-sm" onClick={onClose}>
            닫기 ✕
          </button>
        </div>

        <div className="panel-card" style={{ marginBottom: 12, fontSize: 12, lineHeight: 1.55 }}>
          <strong>도시 다양성 지수: {state.cityDiversityIndex} / 100</strong> —{' '}
          {state.cityDiversityIndex >= 60
            ? '골목마다 개성 있는 독립 상점들이 활짝 불을 밝히고 있습니다!'
            : state.cityDiversityIndex <= 38
              ? '효율적이지만 획일화되고 있습니다. 이웃 독립 가게들이 시안색 AI 체인으로 바뀌는 중입니다.'
              : '대형 AI 추천 체인과 개성 있는 골목 상점이 팽팽하게 공존하는 상권입니다.'}
        </div>

        <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(170px, 1fr))', gap: 10, marginBottom: 14 }}>
          {/* Player Main Shop */}
          <div className="panel-card" style={{ border: '2px solid #d96b43', background: '#fff7f2' }}>
            <span className="tag-chip local">★ 내 본점 (Lv.{state.shopLevel})</span>
            <div style={{ fontWeight: 800, fontSize: 14, marginTop: 4 }}>{state.shopName}</div>
            <div style={{ fontSize: 11, color: '#57534e', marginTop: 2 }}>
              {pack.nameKo} · 📡 {state.aiVisibilityMeter} / ♥ {state.belovedMeter}
            </div>
          </div>

          {/* Rival Shop */}
          <div className="panel-card ai-box">
            <span className="tag-chip ai">⚡ 경쟁 상점</span>
            <div style={{ fontWeight: 800, fontSize: 14, marginTop: 4 }}>{state.rival.nameKo}</div>
            <div style={{ fontSize: 11, color: '#0369a1', marginTop: 2 }}>
              AI 추천 1~3위 저마진 집중 공략 중
            </div>
          </div>

          {/* 2nd Branch / Annex Plot */}
          <div className="panel-card" style={{ borderStyle: state.growthBranch.chosen === 'none' ? 'dashed' : 'solid' }}>
            <span className="tag-chip">🚀 확장 부지</span>
            <div style={{ fontWeight: 800, fontSize: 14, marginTop: 4 }}>
              {state.growthBranch.chosen === 'franchise_2nd'
                ? state.growthBranch.secondBranchName
                : state.growthBranch.chosen === 'flagship'
                  ? '본점 플래그십 통합 확장'
                  : state.growthBranch.chosen === 'new_sector_annex'
                    ? '신규 업종 별관 영업 중'
                    : '미개척 부지 (설비·확장에서 선택)'}
            </div>
            <div style={{ fontSize: 11, color: '#57534e', marginTop: 2 }}>
              {state.growthBranch.chosen === 'franchise_2nd'
                ? `매일 약 +₩${(state.growthBranch.secondBranchDailyRevenue ?? 0).toLocaleString()} 합산`
                : '본점 심화 · 2호점 · 신업종 도전 가능'}
            </div>
          </div>

          {/* Dynamic Neighbor Shops reacting to cityDiversityIndex! */}
          {INDIE_NEIGHBORS.map((nb, idx) => {
            const survived = idx < indieSurvivors;
            return (
              <div
                key={nb.name}
                className={`panel-card ${survived ? '' : 'ai-box'}`}
                style={{ opacity: survived ? 1 : 0.9 }}
              >
                <span className={`tag-chip ${survived ? 'local' : 'ai'}`}>
                  {survived ? '🌱 독립 이웃 가게' : '📡 AI 체인 전환됨'}
                </span>
                <div style={{ fontWeight: 800, fontSize: 13, marginTop: 4 }}>
                  {survived ? nb.name : `ALGO CHAIN #${11 + idx}`}
                </div>
                <div style={{ fontSize: 11, color: '#57534e', marginTop: 2 }}>
                  {survived ? nb.desc : 'AI 추천 1위 품목만 파는 표준화 체인점으로 교체됨'}
                </div>
              </div>
            );
          })}
        </div>

        {/* Quarterly Chronicles for Endless Mode */}
        {state.chronicles.length > 0 && (
          <div className="panel-card">
            <div style={{ fontWeight: 800, fontSize: 13, marginBottom: 6 }}>📜 도시 소비 연대기</div>
            {state.chronicles.map((ch) => (
              <div key={ch.quarter} style={{ fontSize: 12, marginBottom: 6 }}>
                <strong>{ch.headline}</strong>
                <div style={{ color: '#57534e' }}>{ch.summary}</div>
              </div>
            ))}
          </div>
        )}
      </div>
    </div>
  );
}
