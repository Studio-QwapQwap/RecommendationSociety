import { useState } from 'react';
import type { GameState, SectorPack, ShelfSlot } from '../sim/types.ts';
import { ALL_SECTOR_PACKS } from '../sim/sectors/index.ts';
import { GENRANK_KO_SURFACES } from '../sim/genrank.ts';
import { DECOR_CATALOG, FLOOR_THEMES } from '../sim/decor.ts';
import { useGameStore, type DrawerTab } from '../store/gameStore.ts';

interface ActionDrawerProps {
  tab: DrawerTab;
  state: GameState;
  pack: SectorPack;
  onClose: () => void;
}

const ARCHETYPE_KO: Record<string, string> = {
  ai_devotee: 'AI 맹신형',
  rational: '합리적 소비형',
  taste_driven: '취향 중심형',
  trend_chaser: '유행 추종형',
  regular: '단골형',
  explorer: '탐험형',
};

export function ActionDrawer({ tab, state, pack, onClose }: ActionDrawerProps) {
  const orderItem = useGameStore((s) => s.orderItem);
  const updateItemPrice = useGameStore((s) => s.updateItemPrice);
  const moveShelfSlot = useGameStore((s) => s.moveShelfSlot);
  const inspectItem = useGameStore((s) => s.inspectItem);
  const setIngredientTier = useGameStore((s) => s.setIngredientTier);
  const createSignatureRecipe = useGameStore((s) => s.createSignatureRecipe);
  const cleanSpaceFacility = useGameStore((s) => s.cleanSpaceFacility);
  const buyEquipmentUpgrade = useGameStore((s) => s.buyEquipmentUpgrade);
  const unlockSubCat = useGameStore((s) => s.unlockSubCat);
  const pickGrowthBranch = useGameStore((s) => s.pickGrowthBranch);
  const syncLiveGenRank = useGameStore((s) => s.syncLiveGenRank);
  const syncingGenRank = useGameStore((s) => s.syncingGenRank);
  const buildTool = useGameStore((s) => s.buildTool);
  const setBuildTool = useGameStore((s) => s.setBuildTool);
  const selectFloorTheme = useGameStore((s) => s.selectFloorTheme);

  // Recipe lab local state
  const bases = pack.recipeComponents?.filter((c) => c.kind === 'base') ?? [];
  const accents = pack.recipeComponents?.filter((c) => c.kind === 'accent') ?? [];
  const styles = pack.recipeComponents?.filter((c) => c.kind === 'style') ?? [];
  const [rBase, setRBase] = useState(bases[0]?.id ?? '');
  const [rAccent, setRAccent] = useState(accents[0]?.id ?? '');
  const [rStyle, setRStyle] = useState(styles[0]?.id ?? '');
  const [rName, setRName] = useState('');

  // Market raw fact viewer toggle
  const [showRawFacts, setShowRawFacts] = useState(false);

  // Annex sector picker for Growth Branch #3
  const otherSectors = ALL_SECTOR_PACKS.filter((p) => p.id !== pack.id);
  const [annexId, setAnnexId] = useState(otherSectors[0]?.id ?? 'coffee');

  if (tab === 'none') return null;

  const titles: Record<Exclude<DrawerTab, 'none'>, string> = {
    stock: pack.engineType === 'space' ? '🎫 이용권·상품 & 공간 관리' : '📦 발주 · 진열 · 가격 책정',
    decor: '🛠️ 매대 설치 · 인테리어 꾸미기',
    recipe: '✨ 시그니처 신메뉴 개발실',
    facility: '⚙️ 설비 · 코너 해금 · 성장 분기',
    market: '📰 주간 시장 브리핑 (GenRank.com)',
    citizens: '📒 시민 & 단골 기억 수첩',
  };

  const primarySnap = state.marketSnapshots[pack.genrankPrimaryKey];

  return (
    <aside className="drawer-overlay" aria-label={titles[tab]}>
      <div className="drawer-header">
        <h2>{titles[tab]}</h2>
        <button type="button" className="btn-sm" onClick={onClose}>
          닫기 ✕
        </button>
      </div>

      <div className="drawer-body">
        {/* ===== TAB 1: STOCK / DISPLAY / PRICING ===== */}
        {tab === 'stock' && (
          <>
            {pack.engineType === 'space' && (
              <div className="panel-card" style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                <div>
                  <div style={{ fontWeight: 800, fontSize: 13 }}>
                    🧹 공간 쾌적도: {Math.round(state.comfortScore * 100)}% · 정기 회원 {state.activeSubscriberCount}명
                  </div>
                  <div style={{ fontSize: 11, color: '#57534e' }}>
                    쾌적도가 50% 아래로 떨어지면 회원 재등록률이 급락합니다.
                  </div>
                </div>
                <button type="button" className="btn-sm active" onClick={cleanSpaceFacility}>
                  정비하기 (AP 1)
                </button>
              </div>
            )}

            {pack.engineType === 'kitchen' && pack.ingredients && (
              <div className="panel-card">
                <div style={{ fontWeight: 800, fontSize: 13, marginBottom: 8 }}>🥬 주방 식자재 등급 설정</div>
                {pack.ingredients.map((ing) => {
                  const curTier = state.ingredientTiers[ing.id] ?? 2;
                  return (
                    <div key={ing.id} style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 6 }}>
                      <span style={{ fontSize: 12, fontWeight: 700 }}>{ing.nameKo}</span>
                      <div style={{ display: 'flex', gap: 4 }}>
                        {ing.tiers.map((t) => (
                          <button
                            key={t.tier}
                            type="button"
                            className={`btn-sm ${curTier === t.tier ? 'active' : ''}`}
                            onClick={() => setIngredientTier(ing.id, t.tier)}
                          >
                            {t.tier}급
                          </button>
                        ))}
                      </div>
                    </div>
                  );
                })}
              </div>
            )}

            {state.items.map((item) => {
              const margin = item.playerPrice - item.currentWholesaleCost;
              const marginPct = Math.round((margin / Math.max(1, item.playerPrice)) * 100);
              const isRivalStocked = state.rival.carriedItemIds.includes(item.id);

              return (
                <div key={item.id} className="panel-card">
                  <div className="item-row-top">
                    <div style={{ fontWeight: 800, fontSize: 14 }}>{item.nameKo}</div>
                    <div style={{ display: 'flex', gap: 4 }}>
                      {item.hypePhase === 'booming' && <span className="tag-chip boom">🔥 급등</span>}
                      {item.hypePhase === 'crashing' && <span className="tag-chip">📉 급락</span>}
                      {item.isSignatureRecipe ? (
                        <span className="tag-chip local">✨ 시그니처</span>
                      ) : item.aiVisibility >= 0.45 ? (
                        <span className="tag-chip ai">📡 AI {Math.round(item.aiVisibility * 100)}%</span>
                      ) : (
                        <span className="tag-chip local">🌱 숨은 로컬</span>
                      )}
                    </div>
                  </div>

                  <div style={{ fontSize: 11, color: '#57534e', marginBottom: 8, display: 'flex', flexWrap: 'wrap', gap: 8 }}>
                    <span>
                      품질:{' '}
                      <strong>
                        {item.inspected
                          ? `${Math.round(item.trueQuality * 100)}점(확정)`
                          : `${Math.round(item.estimatedQualityRange[0] * 100)}~${Math.round(item.estimatedQualityRange[1] * 100)}?`}
                      </strong>
                    </span>
                    <span>입소문: {Math.round(item.wordOfMouth * 100)}%</span>
                    {pack.engineType !== 'space' && (
                      <span>
                        재고: <strong>{item.stock}</strong> (신선 {Math.round(item.freshness * 100)}%)
                      </span>
                    )}
                    {isRivalStocked && <span style={{ color: '#0284c7' }}>⚡ 경쟁점 취급중</span>}
                  </div>

                  {/* Price Slider */}
                  <div style={{ display: 'flex', alignItems: 'center', gap: 8, marginBottom: 8 }}>
                    <span style={{ fontSize: 11, minWidth: 94 }}>
                      판매가 <strong>₩{item.playerPrice.toLocaleString()}</strong>
                    </span>
                    <input
                      type="range"
                      min={Math.round(item.recommendedPrice * 0.6)}
                      max={Math.round(item.recommendedPrice * 1.65)}
                      step={100}
                      value={item.playerPrice}
                      onChange={(e) => updateItemPrice(item.id, Number(e.target.value))}
                      style={{ flex: 1 }}
                    />
                    <span style={{ fontSize: 11, color: margin > 0 ? '#15803d' : '#dc2626', fontWeight: 700 }}>
                      마진 {marginPct}%
                    </span>
                  </div>

                  {/* Shelf Slot + Order + Inspect buttons */}
                  <div style={{ display: 'flex', flexWrap: 'wrap', gap: 5, alignItems: 'center' }}>
                    {(['window', 'main', 'curation', 'none'] as ShelfSlot[]).map((sl) => (
                      <button
                        key={sl}
                        type="button"
                        className={`btn-sm ${item.shelfSlot === sl ? 'active' : ''}`}
                        onClick={() => moveShelfSlot(item.id, sl)}
                      >
                        {sl === 'window' ? '쇼윈도' : sl === 'main' ? '매대' : sl === 'curation' ? '✍큐레이션' : '창고'}
                      </button>
                    ))}

                    {pack.engineType !== 'space' && (
                      <>
                        <button
                          type="button"
                          className="btn-sm cyan"
                          onClick={() => orderItem(item.id, 5)}
                        >
                          +5발주 (₩{(item.currentWholesaleCost * 5).toLocaleString()})
                        </button>
                        <button
                          type="button"
                          className="btn-sm cyan"
                          onClick={() => orderItem(item.id, 10)}
                        >
                          +10
                        </button>
                      </>
                    )}

                    {!item.inspected && (
                      <button type="button" className="btn-sm" onClick={() => inspectItem(item.id)}>
                        🔍 검수 (AP 1)
                      </button>
                    )}
                  </div>
                </div>
              );
            })}
          </>
        )}

        {/* ===== TAB: DECORATE & SHELF PLACEMENT ===== */}
        {tab === 'decor' && (
          <>
            <div className="panel-card" style={{ background: '#fff7f2', borderColor: '#d96b43' }}>
              <div style={{ fontWeight: 800, fontSize: 13, marginBottom: 6 }}>
                🛠️ 바닥 타일 편집 도구 (매장 화면의 초록 칸을 직접 클릭!)
              </div>
              <div style={{ display: 'flex', gap: 6, flexWrap: 'wrap' }}>
                <button
                  type="button"
                  className={`btn-sm ${buildTool.mode === 'move' ? 'active' : ''}`}
                  onClick={() =>
                    setBuildTool(buildTool.mode === 'move' ? { mode: 'none' } : { mode: 'move' })
                  }
                >
                  ✋ 매대·계산대 이동
                </button>
                <button
                  type="button"
                  className={`btn-sm ${buildTool.mode === 'remove' ? 'active' : ''}`}
                  onClick={() =>
                    setBuildTool(buildTool.mode === 'remove' ? { mode: 'none' } : { mode: 'remove' })
                  }
                >
                  🧹 철거 (50% 환급)
                </button>
                {buildTool.mode !== 'none' && (
                  <button type="button" className="btn-sm" onClick={() => setBuildTool({ mode: 'none' })}>
                    선택 해제
                  </button>
                )}
              </div>
              {buildTool.mode !== 'none' && (
                <div style={{ fontSize: 11, color: '#b8522d', marginTop: 6, fontWeight: 700 }}>
                  {buildTool.mode === 'place'
                    ? '👉 왼쪽 매장 바닥의 빈 초록 타일을 클릭해 설치하세요!'
                    : buildTool.mode === 'move'
                      ? buildTool.movingObjectId
                        ? '👉 이동할 빈 초록 타일을 클릭하세요!'
                        : '👉 옮기고 싶은 매대·계산대·소품을 먼저 클릭하세요!'
                      : '👉 철거할 소품이나 매대를 클릭하세요! (계산대는 이동만 가능)'}
                </div>
              )}
            </div>

            <div className="panel-card">
              <div style={{ fontWeight: 800, fontSize: 13, marginBottom: 8 }}>
                🪑 매대 & 인테리어 소품 설치 (현재 매대 {state.layout.objects.filter((o) => o.kind === 'shelf').length}/8칸)
              </div>
              <div style={{ display: 'flex', flexDirection: 'column', gap: 6 }}>
                {DECOR_CATALOG.map((dec) => {
                  const selected = buildTool.mode === 'place' && buildTool.defId === dec.id;
                  return (
                    <div
                      key={dec.id}
                      style={{
                        display: 'flex',
                        justifyContent: 'space-between',
                        alignItems: 'center',
                        gap: 8,
                        padding: '8px 10px',
                        borderRadius: 10,
                        background: selected ? '#fff3eb' : '#fff',
                        border: selected ? '1.5px solid #d96b43' : '1px solid #e7e5e4',
                      }}
                    >
                      <div>
                        <div style={{ fontWeight: 800, fontSize: 13 }}>
                          {dec.icon} {dec.nameKo}
                        </div>
                        <div style={{ fontSize: 11, color: '#57534e' }}>{dec.description}</div>
                      </div>
                      <button
                        type="button"
                        className={`btn-sm ${selected ? 'active' : 'cyan'}`}
                        style={{ whiteSpace: 'nowrap' }}
                        disabled={state.cash < dec.cost}
                        onClick={() =>
                          setBuildTool(selected ? { mode: 'none' } : { mode: 'place', defId: dec.id })
                        }
                      >
                        {selected ? '배치중…' : `₩${dec.cost.toLocaleString()}`}
                      </button>
                    </div>
                  );
                })}
              </div>
            </div>

            <div className="panel-card">
              <div style={{ fontWeight: 800, fontSize: 13, marginBottom: 8 }}>🎨 바닥재 & 벽지 테마</div>
              <div style={{ display: 'flex', flexDirection: 'column', gap: 6 }}>
                {FLOOR_THEMES.map((th) => {
                  const active = state.layout.floorTheme === th.id;
                  const owned = state.layout.unlockedThemes.includes(th.id);
                  return (
                    <div
                      key={th.id}
                      style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', gap: 8 }}
                    >
                      <div style={{ fontSize: 12 }}>
                        <strong>{th.nameKo}</strong>
                        <div style={{ fontSize: 11, color: '#57534e' }}>{th.accentDesc}</div>
                      </div>
                      <button
                        type="button"
                        className={`btn-sm ${active ? 'active' : ''}`}
                        disabled={active || (!owned && state.cash < th.cost)}
                        onClick={() => selectFloorTheme(th.id)}
                      >
                        {active ? '적용중' : owned ? '적용' : `₩${th.cost.toLocaleString()}`}
                      </button>
                    </div>
                  );
                })}
              </div>
            </div>
          </>
        )}

        {/* ===== TAB 2: SIGNATURE RECIPE LAB (Kitchen Only) ===== */}
        {tab === 'recipe' && (
          <div className="panel-card">
            <h3 style={{ margin: '0 0 6px', fontSize: 15 }}>🧪 나만의 시그니처 신메뉴 개발</h3>
            <p style={{ margin: '0 0 12px', fontSize: 12, color: '#57534e', lineHeight: 1.5 }}>
              AI 추천 순위엔 0점으로 시작하지만, 높은 품질과 개성으로 동네 단골과 입소문을 폭발시키는 비장의 무기입니다.
              {state.startupType === 'franchise' && (
                <strong style={{ display: 'block', color: '#dc2626', marginTop: 6 }}>
                  ※ 프랜차이즈 가맹점은 본사 규정상 자체 신메뉴를 출시할 수 없습니다!
                </strong>
              )}
            </p>

            <div style={{ display: 'flex', flexDirection: 'column', gap: 10 }}>
              <div>
                <div style={{ fontSize: 12, fontWeight: 700, marginBottom: 4 }}>1) 메인 베이스</div>
                <div style={{ display: 'flex', gap: 6, flexWrap: 'wrap' }}>
                  {bases.map((b) => (
                    <button key={b.id} type="button" className={`btn-sm ${rBase === b.id ? 'active' : ''}`} onClick={() => setRBase(b.id)}>
                      {b.nameKo}
                    </button>
                  ))}
                </div>
              </div>
              <div>
                <div style={{ fontSize: 12, fontWeight: 700, marginBottom: 4 }}>2) 포인트 식자재·소스</div>
                <div style={{ display: 'flex', gap: 6, flexWrap: 'wrap' }}>
                  {accents.map((a) => (
                    <button key={a.id} type="button" className={`btn-sm ${rAccent === a.id ? 'active' : ''}`} onClick={() => setRAccent(a.id)}>
                      {a.nameKo}
                    </button>
                  ))}
                </div>
              </div>
              <div>
                <div style={{ fontSize: 12, fontWeight: 700, marginBottom: 4 }}>3) 조리 스타일</div>
                <div style={{ display: 'flex', gap: 6, flexWrap: 'wrap' }}>
                  {styles.map((st) => (
                    <button key={st.id} type="button" className={`btn-sm ${rStyle === st.id ? 'active' : ''}`} onClick={() => setRStyle(st.id)}>
                      {st.nameKo}
                    </button>
                  ))}
                </div>
              </div>
              <div>
                <div style={{ fontSize: 12, fontWeight: 700, marginBottom: 4 }}>4) 신메뉴 이름 (비워두면 자동 작명)</div>
                <input
                  type="text"
                  className="text-input"
                  value={rName}
                  onChange={(e) => setRName(e.target.value)}
                  placeholder="예: 골목 비법 마늘간장 후라이드"
                  maxLength={24}
                />
              </div>

              <button
                type="button"
                className="btn-primary"
                disabled={state.startupType === 'franchise' || state.actionPoints < 1}
                onClick={() => {
                  createSignatureRecipe(rBase, rAccent, rStyle, rName);
                  setRName('');
                }}
              >
                ✨ 신메뉴 개발하기 (AP 1 · ₩{Math.round(pack.startingCapital * 0.04).toLocaleString()})
              </button>
            </div>
          </div>
        )}

        {/* ===== TAB 3: EQUIPMENT, SUB-CATEGORIES & 3-WAY GROWTH BRANCH ===== */}
        {tab === 'facility' && (
          <>
            <div className="panel-card">
              <div style={{ fontWeight: 800, fontSize: 13, marginBottom: 8 }}>⚙️ 업종 고유 설비 업그레이드</div>
              {pack.equipments.map((eq) => {
                const lvl = state.equipmentLevels[eq.id] ?? 1;
                const cost = Math.round(eq.baseUpgradeCost * 1.9 * Math.pow(1.85, lvl - 1));
                return (
                  <div
                    key={eq.id}
                    style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', gap: 8, marginBottom: 8 }}
                  >
                    <div>
                      <div style={{ fontWeight: 700, fontSize: 13 }}>
                        {eq.nameKo} <span style={{ color: '#b45309' }}>Lv.{lvl}/{eq.maxLevel}</span>
                      </div>
                      <div style={{ fontSize: 11, color: '#57534e' }}>{eq.description}</div>
                    </div>
                    <button
                      type="button"
                      className="btn-sm active"
                      disabled={lvl >= eq.maxLevel || state.cash < cost}
                      onClick={() => buyEquipmentUpgrade(eq.id)}
                    >
                      {lvl >= eq.maxLevel ? 'MAX' : `₩${cost.toLocaleString()}`}
                    </button>
                  </div>
                );
              })}
            </div>

            <div className="panel-card">
              <div style={{ fontWeight: 800, fontSize: 13, marginBottom: 8 }}>
                📦 세부 카테고리 코너 해금 (업종 숙련도 {Math.round(state.sectorMastery)}%)
              </div>
              {pack.subCategories.map((sc) => {
                const unlocked = state.unlockedSubCategoryIds.includes(sc.id);
                return (
                  <div
                    key={sc.id}
                    style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 6 }}
                  >
                    <div style={{ fontSize: 12 }}>
                      <strong>{sc.nameKo}</strong>
                      {!unlocked && (
                        <span style={{ color: '#78716c', marginLeft: 6 }}>
                          (필요 평판 ★{sc.requiredReputation})
                        </span>
                      )}
                    </div>
                    {unlocked ? (
                      <span className="tag-chip local">운영중</span>
                    ) : (
                      <button
                        type="button"
                        className="btn-sm active"
                        disabled={state.reputation < sc.requiredReputation || state.cash < Math.round(sc.unlockCost * 1.75)}
                        onClick={() => unlockSubCat(sc.id)}
                      >
                        해금 ₩{Math.round(sc.unlockCost * 1.75).toLocaleString()}
                      </button>
                    )}
                  </div>
                );
              })}
            </div>

            <div className="panel-card ai-box">
              <div style={{ fontWeight: 800, fontSize: 13, marginBottom: 4 }}>🚀 중후반 3갈래 성장 분기</div>
              {state.growthBranch.chosen !== 'none' ? (
                <div style={{ fontSize: 12, color: '#0369a1', fontWeight: 700 }}>
                  ✅ 선택 완료:{' '}
                  {state.growthBranch.chosen === 'flagship'
                    ? '본점 플래그십 심화 (Lv.3)'
                    : state.growthBranch.chosen === 'franchise_2nd'
                      ? `${state.growthBranch.secondBranchName} 출점 영업 중!`
                      : `신규 업종 별관 확장 완료!`}
                </div>
              ) : (
                <>
                  <p style={{ fontSize: 11, color: '#475569', margin: '0 0 8px' }}>
                    투자금 <strong>₩{Math.round(pack.startingCapital * 0.58).toLocaleString()}</strong>으로 매장을 다음 단계로 도약시키세요 (중후반 성장 분기).
                  </p>
                  <div style={{ display: 'flex', flexDirection: 'column', gap: 6 }}>
                    <button
                      type="button"
                      className="btn-sm"
                      style={{ textAlign: 'left', padding: 8 }}
                      disabled={state.cash < Math.round(pack.startingCapital * 0.58)}
                      onClick={() => pickGrowthBranch('flagship')}
                    >
                      🏆 <strong>1) 본점 플래그십 심화</strong> — 진열 8칸 + Tier 3 명장 브랜드 해금 + 평판 급상승
                    </button>
                    <button
                      type="button"
                      className="btn-sm"
                      style={{ textAlign: 'left', padding: 8 }}
                      disabled={state.cash < Math.round(pack.startingCapital * 0.58)}
                      onClick={() => pickGrowthBranch('franchise_2nd')}
                    >
                      🏢 <strong>2) 내 브랜드 프랜차이즈 2호점 출점</strong> — 타 상권 2호점 매일 추가 매출 발생!
                    </button>
                    <div style={{ display: 'flex', gap: 6 }}>
                      <select
                        className="text-input"
                        style={{ padding: '6px 8px', fontSize: 12 }}
                        value={annexId}
                        onChange={(e) => setAnnexId(e.target.value)}
                      >
                        {otherSectors.map((os) => (
                          <option key={os.id} value={os.id}>
                            [{os.code}] {os.nameKo}
                          </option>
                        ))}
                      </select>
                      <button
                        type="button"
                        className="btn-sm active"
                        style={{ whiteSpace: 'nowrap' }}
                        disabled={state.cash < Math.round(pack.startingCapital * 0.58)}
                        onClick={() => pickGrowthBranch('new_sector_annex', annexId)}
                      >
                        🌈 3) 신업종 도전
                      </button>
                    </div>
                  </div>
                </>
              )}
            </div>
          </>
        )}

        {/* ===== TAB 4: MARKET BRIEFING & DUAL-LAYER REAL GENRANK VIEWER ===== */}
        {tab === 'market' && primarySnap && (
          <>
            <div className="panel-card ai-box">
              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 6 }}>
                <span className="tag-chip ai">
                  📡 출처: {primarySnap.sourceAttribution} · {primarySnap.status}
                </span>
                <button
                  type="button"
                  className="btn-sm cyan"
                  disabled={syncingGenRank}
                  onClick={() => void syncLiveGenRank(true)}
                >
                  {syncingGenRank ? '동기화 중...' : '↻ 실데이터 갱신'}
                </button>
              </div>
              <div style={{ fontSize: 12, color: '#0f172a', lineHeight: 1.55 }}>
                <strong>에디션:</strong> {primarySnap.weekStart} ({primarySnap.methodologyVersion})<br />
                <strong>주요 인용 출처:</strong> {primarySnap.topCitations.join(' · ')}
              </div>
              <div style={{ marginTop: 8, display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                <a
                  href={primarySnap.sourceUrl}
                  target="_blank"
                  rel="noreferrer"
                  style={{ fontSize: 11, color: '#0369a1', fontWeight: 700 }}
                >
                  GenRank.com 원본 지수 페이지 열기 ↗
                </a>
                <button
                  type="button"
                  className="btn-sm active"
                  onClick={() => setShowRawFacts((v) => !v)}
                >
                  {showRawFacts ? '게임 시장 보기' : '📡 현실 GenRank 원본 보기'}
                </button>
              </div>
            </div>

            {showRawFacts ? (
              <div className="panel-card">
                <div style={{ fontWeight: 800, fontSize: 13, marginBottom: 4 }}>
                  {primarySnap.status === 'SIMULATION_FALLBACK'
                    ? '📦 오프라인 기준 스냅샷 (프록시 미연결 — 참고 분포)'
                    : `📡 현실 GenRank.com 순위 팩트 (${primarySnap.status} · 가공 없음)`}
                </div>
                <p style={{ fontSize: 11, color: '#57534e', margin: '0 0 8px' }}>
                  {primarySnap.status === 'SIMULATION_FALLBACK'
                    ? '현재 API 프록시가 꺼져 있어 오프라인 검증용 스냅샷이 표시 중입니다. 로컬 Workers 프록시를 실행하고 [실데이터 갱신]을 누르면 실제 LIVE 순위로 전환됩니다.'
                    : '아래 실존 브랜드 순위는 게임 내 가상 브랜드의 AI 주목도·유행 분포에만 반영되며, 게임 속 품질/리뷰 평가는 모두 가상 브랜드에 한해 적용됩니다.'}
                </p>
                {primarySnap.entries.slice(0, 10).map((e) => (
                  <div key={e.rank} className="receipt-line">
                    <span>
                      <strong>#{e.rank}</strong> {e.originalFact?.realBrandName ?? `Rank ${e.rank}`}
                    </span>
                    <span style={{ color: '#0369a1', fontWeight: 700 }}>
                      점수 {e.originalFact?.score.toFixed(1)} · 정규화 {Math.round(e.aiVisibility * 100)}%
                    </span>
                  </div>
                ))}
              </div>
            ) : (
              <div className="panel-card">
                <div style={{ fontWeight: 800, fontSize: 13, marginBottom: 6 }}>🤖 도시 내 6개 AI 서비스 점유 패널</div>
                <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 6, fontSize: 11 }}>
                  {Object.entries(GENRANK_KO_SURFACES).map(([k, v]) => (
                    <div key={k} style={{ background: '#fff', padding: '6px 8px', borderRadius: 8, border: '1px solid #e7e5e4' }}>
                      <strong>{v.nameKo}</strong> · 가중치 {Math.round(v.weight * 100)}%
                    </div>
                  ))}
                </div>
                <div style={{ marginTop: 10, fontSize: 12, color: '#44403c', lineHeight: 1.55 }}>
                  <strong>⚡ 경쟁 상점 ({state.rival.nameKo}):</strong> AI 추천 상위 3개 상품을 저마진(기준가 96~102%)으로 공격 판매 중입니다. AI 1위 상품만 폭리로 팔면 손님이 길 건너 경쟁점으로 이탈합니다.
                </div>
              </div>
            )}
          </>
        )}

        {/* ===== TAB 5: CITIZEN & REGULAR MEMORY NOTEBOOK ===== */}
        {tab === 'citizens' && (
          <>
            <div className="panel-card" style={{ fontSize: 12 }}>
              <strong>도시 영구 시민 {state.citizens.length}명</strong> 중 단골{' '}
              <strong style={{ color: '#b45309' }}>
                {state.citizens.filter((c) => c.isRegular).length}명
              </strong>{' '}
              확보 · 도시 다양성 지수 <strong>{state.cityDiversityIndex}/100</strong>
            </div>

            {[...state.citizens]
              .sort((a, b) => b.shopTrust - a.shopTrust)
              .slice(0, 14)
              .map((cit) => (
                <div key={cit.id} className="panel-card">
                  <div className="item-row-top">
                    <strong>
                      {cit.isRegular ? '★ ' : ''}
                      {cit.name} ({ARCHETYPE_KO[cit.archetype]})
                    </strong>
                    <span className={`tag-chip ${cit.isRegular ? 'local' : 'ai'}`}>
                      신뢰 {Math.round((cit.shopTrust + 1) * 50)}% · 방문 {cit.visits}회
                    </span>
                  </div>
                  <div style={{ fontSize: 11, color: '#57534e' }}>
                    주로 쓰는 AI: <strong>{GENRANK_KO_SURFACES[cit.preferredAi].nameKo}</strong> · AI 의존도{' '}
                    {Math.round(Math.max(0, cit.aiDependency) * 100)}% · 취향 [{cit.tasteTags.join(', ')}]
                  </div>
                  {cit.memories.length > 0 && (
                    <div style={{ fontSize: 11, color: '#78716c', marginTop: 4 }}>
                      최근 기억: Day {cit.memories[cit.memories.length - 1].day} 구매 만족도{' '}
                      {Math.round(cit.memories[cit.memories.length - 1].satisfaction * 100)}점
                    </div>
                  )}
                </div>
              ))}
          </>
        )}
      </div>
    </aside>
  );
}
