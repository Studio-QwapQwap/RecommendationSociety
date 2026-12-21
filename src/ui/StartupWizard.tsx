import { useMemo, useState } from 'react';
import type { GameMode, MarketMode, SectorGroup, StartupType } from '../sim/types.ts';
import { ALL_SECTOR_PACKS, getSectorPackById } from '../sim/sectors/index.ts';
import { useGameStore } from '../store/gameStore.ts';

const GROUP_LABELS: Record<SectorGroup, string> = {
  food_kitchen: '🍳 요식 · 제조형 (15)',
  retail_shop: '🛍️ 리테일 · 전문판매점 (11)',
  space_service: '🏋️ 공간 · 멤버십 서비스 (3)',
};

export function StartupWizard() {
  const goToTitle = useGameStore((s) => s.goToTitle);
  const startNewShop = useGameStore((s) => s.startNewShop);

  const [group, setGroup] = useState<SectorGroup>('food_kitchen');
  const [selectedSectorId, setSelectedSectorId] = useState<string>('chicken');
  const [startupType, setStartupType] = useState<StartupType>('independent');
  const [franchiseId, setFranchiseId] = useState<string>('');
  const [mode, setMode] = useState<GameMode>('standard_28');
  const [marketMode, setMarketMode] = useState<MarketMode>('historical_replay');
  const [useTestMarketData, setUseTestMarketData] = useState<boolean>(true);
  const [startWeekIndex, setStartWeekIndex] = useState<number>(0);
  const [shopName, setShopName] = useState<string>('');
  const [launching, setLaunching] = useState(false);

  const groupPacks = useMemo(
    () => ALL_SECTOR_PACKS.filter((p) => p.group === group),
    [group],
  );

  const selectedPack = useMemo(
    () => getSectorPackById(selectedSectorId),
    [selectedSectorId],
  );

  const activeFranchise =
    selectedPack.franchiseTemplates.find((f) => f.id === franchiseId) ??
    selectedPack.franchiseTemplates[0];

  const handleSelectGroup = (g: SectorGroup) => {
    setGroup(g);
    const first = ALL_SECTOR_PACKS.find((p) => p.group === g);
    if (first) {
      setSelectedSectorId(first.id);
      setFranchiseId(first.franchiseTemplates[0]?.id ?? '');
    }
  };

  const handleSelectPack = (id: string) => {
    setSelectedSectorId(id);
    const p = getSectorPackById(id);
    setFranchiseId(p.franchiseTemplates[0]?.id ?? '');
  };

  const handleLaunch = async () => {
    setLaunching(true);
    await startNewShop({
      sectorId: selectedPack.id,
      startupType,
      franchiseId: startupType === 'franchise' ? activeFranchise?.id : null,
      mode,
      marketMode,
      useTestMarketData,
      startWeekIndex,
      shopName,
    });
    setLaunching(false);
  };

  return (
    <div className="wizard-shell">
      <div className="wizard-header">
        <div>
          <h1 style={{ margin: 0, fontSize: 24 }}>🏪 창업 업종 및 경영 방식 선택</h1>
          <p style={{ margin: '4px 0 0', fontSize: 13, color: '#57534e' }}>
            GenRank.com 실제 카테고리와 연결된 <strong>29개 업종</strong> 중 원하는 매장을 골라 창업하세요.
          </p>
        </div>
        <button type="button" className="btn-secondary" onClick={goToTitle}>
          ← 타이틀로
        </button>
      </div>

      <div className="group-tabs">
        {(Object.keys(GROUP_LABELS) as SectorGroup[]).map((g) => (
          <button
            key={g}
            type="button"
            className={`group-tab ${group === g ? 'active' : ''}`}
            onClick={() => handleSelectGroup(g)}
          >
            {GROUP_LABELS[g]}
          </button>
        ))}
      </div>

      <div className="sector-grid">
        {groupPacks.map((p) => (
          <button
            key={p.id}
            type="button"
            className={`sector-card ${selectedSectorId === p.id ? 'selected' : ''}`}
            onClick={() => handleSelectPack(p.id)}
          >
            <div className="sector-card-top">
              <span>{p.code}</span>
              <span>
                {p.isUnmannedCapable ? '🤖 무인 가능' : p.engineType === 'kitchen' ? '신메뉴 개발' : p.engineType === 'space' ? '정기권·쾌적도' : '브랜드 입점'}
              </span>
            </div>
            <h3>{p.nameKo}</h3>
            <p>{p.tagline}</p>
          </button>
        ))}
      </div>

      <div className="wizard-config">
        <div>
          <div style={{ display: 'flex', alignItems: 'center', gap: 8, marginBottom: 6 }}>
            <span className="tag-chip ai">{selectedPack.code}</span>
            <h2 style={{ margin: 0, fontSize: 19 }}>{selectedPack.nameKo}</h2>
          </div>
          <p style={{ margin: '0 0 12px', fontSize: 13, color: '#57534e' }}>{selectedPack.tagline}</p>

          <div className="panel-card" style={{ marginBottom: 12 }}>
            <div style={{ fontSize: 12, fontWeight: 700, marginBottom: 6 }}>📦 세부 카테고리 구성</div>
            <div style={{ display: 'flex', flexWrap: 'wrap', gap: 6 }}>
              {selectedPack.subCategories.map((sc) => (
                <span key={sc.id} className={`tag-chip ${sc.unlockedByDefault ? 'local' : ''}`}>
                  {sc.unlockedByDefault ? '✓ ' : '🔒 '}
                  {sc.nameKo}
                </span>
              ))}
            </div>
          </div>

          <div className="panel-card">
            <div style={{ fontSize: 12, fontWeight: 700, marginBottom: 6 }}>⚙️ 업종 고유 설비 3종</div>
            <ul style={{ margin: 0, paddingLeft: 18, fontSize: 12, color: '#44403c', lineHeight: 1.7 }}>
              {selectedPack.equipments.map((eq) => (
                <li key={eq.id}>
                  <strong>{eq.nameKo}</strong> — {eq.description}
                </li>
              ))}
            </ul>
          </div>
        </div>

        <div>
          <div style={{ fontSize: 13, fontWeight: 800 }}>1. 창업 형태 선택 (핵심 갈림길!)</div>
          <div className="startup-choice-row">
            <button
              type="button"
              className={`choice-box ${startupType === 'independent' ? 'active-in' : ''}`}
              onClick={() => setStartupType('independent')}
            >
              <div style={{ fontWeight: 800, fontSize: 14, marginBottom: 4 }}>🌱 개인 독립 창업</div>
              <div style={{ fontSize: 11, color: '#57534e', lineHeight: 1.45 }}>
                가맹비·로열티 0원, 신메뉴·큐레이션 100% 자유! 대신 <strong>AI 추천 0점(무명)</strong>에서 시작.
              </div>
            </button>
            <button
              type="button"
              className={`choice-box ${startupType === 'franchise' ? 'active-fr' : ''}`}
              onClick={() => setStartupType('franchise')}
            >
              <div style={{ fontWeight: 800, fontSize: 14, marginBottom: 4 }}>📡 프랜차이즈 가맹</div>
              <div style={{ fontSize: 11, color: '#0369a1', lineHeight: 1.45 }}>
                개업 첫날부터 <strong>AI 추천 상위 버프</strong>! 단 가맹비·로열티 부담 & 신메뉴 자유 개발 불가.
              </div>
            </button>
          </div>

          {startupType === 'franchise' && (
            <div className="panel-card ai-box" style={{ marginBottom: 12 }}>
              <div style={{ fontSize: 12, fontWeight: 700, marginBottom: 6 }}>가맹 브랜드 선택 (가상 브랜드 · GenRank 상위 연동)</div>
              <div style={{ display: 'flex', flexDirection: 'column', gap: 6 }}>
                {selectedPack.franchiseTemplates.map((fr) => (
                  <button
                    key={fr.id}
                    type="button"
                    className={`btn-sm ${activeFranchise?.id === fr.id ? 'active' : ''}`}
                    style={{ textAlign: 'left', padding: '8px 10px' }}
                    onClick={() => setFranchiseId(fr.id)}
                  >
                    <strong>{fr.nameKo}</strong> · 가맹비 ₩{fr.joinFee.toLocaleString()} · 로열티 {Math.round(fr.royaltyRate * 100)}%
                  </button>
                ))}
              </div>
            </div>
          )}

          <div style={{ fontSize: 13, fontWeight: 800, marginBottom: 6 }}>2. GenRank 시장 데이터 방식 (1주 = 1영업일)</div>
          <div style={{ display: 'flex', gap: 6, flexWrap: 'wrap', marginBottom: 10 }}>
            <button
              type="button"
              className={`btn-sm ${marketMode === 'historical_replay' && useTestMarketData ? 'active' : ''}`}
              onClick={() => {
                setMarketMode('historical_replay');
                setUseTestMarketData(true);
              }}
            >
              🧪 역사 재현 (테스트 데이터 · 1·2일차 변동 검증)
            </button>
            <button
              type="button"
              className={`btn-sm ${marketMode === 'historical_replay' && !useTestMarketData ? 'active' : ''}`}
              onClick={() => {
                setMarketMode('historical_replay');
                setUseTestMarketData(false);
              }}
            >
              📡 역사 재현 (GenRank 실데이터)
            </button>
            <button
              type="button"
              className={`btn-sm ${marketMode === 'free_sandbox' ? 'active' : ''}`}
              onClick={() => {
                setMarketMode('free_sandbox');
                setUseTestMarketData(true);
              }}
            >
              🎲 자유 경영 (동적 엔진)
            </button>
          </div>

          {marketMode === 'historical_replay' && (
            <div style={{ display: 'flex', alignItems: 'center', gap: 6, marginBottom: 12, fontSize: 12 }}>
              <span style={{ color: '#57534e', fontWeight: 700 }}>시작 주차:</span>
              {[
                { idx: 0, label: '1주차 (2026-11-01)' },
                { idx: 2, label: '3주차 (2026-11-15)' },
                { idx: 4, label: '5주차 (2026-11-29)' },
              ].map((w) => (
                <button
                  key={w.idx}
                  type="button"
                  className={`btn-sm ${startWeekIndex === w.idx ? 'active' : ''}`}
                  onClick={() => setStartWeekIndex(w.idx)}
                >
                  {w.label}
                </button>
              ))}
            </div>
          )}

          <div style={{ fontSize: 13, fontWeight: 800, marginBottom: 6 }}>3. 진행 방식 (결산 후 무한 이어하기 지원!)</div>
          <div style={{ display: 'flex', gap: 6, flexWrap: 'wrap', marginBottom: 14 }}>
            <button
              type="button"
              className={`btn-sm ${mode === 'standard_28' ? 'active' : ''}`}
              onClick={() => setMode('standard_28')}
            >
              표준 결산 (28일 → 무한)
            </button>
            <button
              type="button"
              className={`btn-sm ${mode === 'quick_14' ? 'active' : ''}`}
              onClick={() => setMode('quick_14')}
            >
              빠른 체험 (14일 → 무한)
            </button>
            <button
              type="button"
              className={`btn-sm ${mode === 'endless' ? 'active' : ''}`}
              onClick={() => setMode('endless')}
            >
              자유 경영 (기한 없음)
            </button>
          </div>

          <div style={{ fontSize: 13, fontWeight: 800, marginBottom: 6 }}>4. 상점 이름 (선택)</div>
          <input
            type="text"
            className="text-input"
            value={shopName}
            onChange={(e) => setShopName(e.target.value)}
            placeholder={
              startupType === 'franchise' && activeFranchise
                ? `${activeFranchise.nameKo} 네오거리점`
                : `나의 작은 ${selectedPack.nameKo}`
            }
            maxLength={24}
          />

          <div
            style={{
              display: 'flex',
              justifyContent: 'space-between',
              alignItems: 'center',
              marginTop: 16,
              paddingTop: 12,
              borderTop: '1px solid var(--border-warm)',
            }}
          >
            <div style={{ fontSize: 12, color: '#57534e' }}>
              초기 자본금:{' '}
              <strong style={{ color: '#1c1917' }}>
                ₩
                {(
                  selectedPack.startingCapital -
                  (startupType === 'franchise' ? activeFranchise?.joinFee ?? 0 : 0)
                ).toLocaleString()}
              </strong>
            </div>
            <button type="button" className="btn-primary" disabled={launching} onClick={handleLaunch}>
              {launching ? '개업 준비 중...' : '🚀 매장 오픈하기'}
            </button>
          </div>
        </div>
      </div>
    </div>
  );
}
