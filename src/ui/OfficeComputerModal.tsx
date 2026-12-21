import { useEffect, useState } from 'react';
import type { SectorPack, ShelfSlot } from '../sim/types.ts';
import { ALL_SECTOR_PACKS } from '../sim/sectors/index.ts';
import { DECOR_CATALOG, FLOOR_THEMES } from '../sim/decor.ts';
import { GENRANK_KO_SURFACES } from '../sim/genrank.ts';
import { useGameStore, type OfficeAppTab } from '../store/gameStore.ts';

const TABS: Array<{ id: OfficeAppTab; icon: string; label: string }> = [
  { id: 'order', icon: '📦', label: '도매 발주' },
  { id: 'price', icon: '🏷️', label: '가격·진열' },
  { id: 'market', icon: '📡', label: 'GenRank 시장' },
  { id: 'staff', icon: '👥', label: '직원 채용' },
  { id: 'decor', icon: '🛠️', label: '인테리어' },
  { id: 'growth', icon: '📈', label: '설비·확장' },
  { id: 'citizens', icon: '📒', label: '단골 수첩' },
];

export function OfficeComputerModal({ pack }: { pack: SectorPack }) {
  const state = useGameStore((s) => s.state);
  const open = useGameStore((s) => s.officePcOpen);
  const tab = useGameStore((s) => s.officePcTab);
  const setTab = useGameStore((s) => s.setOfficePcTab);
  const closeOfficePc = useGameStore((s) => s.closeOfficePc);
  const isDayAnimating = useGameStore((s) => s.isDayAnimating);

  const orderBox = useGameStore((s) => s.orderBox);
  const updateItemPrice = useGameStore((s) => s.updateItemPrice);
  const moveShelfSlot = useGameStore((s) => s.moveShelfSlot);
  const inspectItem = useGameStore((s) => s.inspectItem);
  const setIngredientTier = useGameStore((s) => s.setIngredientTier);
  const createSignatureRecipe = useGameStore((s) => s.createSignatureRecipe);
  const cleanSpaceFacility = useGameStore((s) => s.cleanSpaceFacility);
  const buyEquipmentUpgrade = useGameStore((s) => s.buyEquipmentUpgrade);
  const unlockSubCat = useGameStore((s) => s.unlockSubCat);
  const pickGrowthBranch = useGameStore((s) => s.pickGrowthBranch);
  const hireStaff = useGameStore((s) => s.hireStaff);
  const setBuildTool = useGameStore((s) => s.setBuildTool);
  const selectFloorTheme = useGameStore((s) => s.selectFloorTheme);
  const syncLiveGenRank = useGameStore((s) => s.syncLiveGenRank);
  const syncingGenRank = useGameStore((s) => s.syncingGenRank);

  // Kitchen recipe state
  const bases = pack.recipeComponents?.filter((c) => c.kind === 'base') ?? [];
  const accents = pack.recipeComponents?.filter((c) => c.kind === 'accent') ?? [];
  const styles = pack.recipeComponents?.filter((c) => c.kind === 'style') ?? [];
  const [baseId, setBaseId] = useState(bases[0]?.id ?? '');
  const [accentId, setAccentId] = useState(accents[0]?.id ?? '');
  const [styleId, setStyleId] = useState(styles[0]?.id ?? '');
  const [recipeName, setRecipeName] = useState('');
  const [annexSectorId, setAnnexSectorId] = useState(
    ALL_SECTOR_PACKS.find((p) => p.id !== pack.id)?.id ?? 'cafe_bakery',
  );

  useEffect(() => {
    if (!open) return;
    const onKey = (e: KeyboardEvent) => {
      if (e.code === 'Escape') closeOfficePc();
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [open, closeOfficePc]);

  if (!open || !state) return null;

  const snap = state.marketSnapshots[pack.genrankPrimaryKey];
  const visibleTabs = pack.engineType === 'kitchen'
    ? [...TABS.slice(0, 2), { id: 'recipe' as OfficeAppTab, icon: '✨', label: '신메뉴' }, ...TABS.slice(2)]
    : TABS;

  const sortedByAi = [...state.items].sort((a, b) => b.aiVisibility - a.aiVisibility);

  return (
    <div className="modal-backdrop" style={{ zIndex: 52 }} onClick={closeOfficePc}>
      <div className="pc-monitor" onClick={(e) => e.stopPropagation()}>
        {/* Monitor OS Title Bar */}
        <div className="pc-topbar">
          <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
            <span className="pc-dots">
              <i style={{ background: '#ef4444' }} />
              <i style={{ background: '#f59e0b' }} />
              <i style={{ background: '#22c55e' }} />
            </span>
            <strong>💻 QwapOS 2.7 — {state.shopName} 사무실 PC</strong>
            <span className="pc-chip">Day {state.day} · ₩{state.cash.toLocaleString()}</span>
          </div>
          <button type="button" className="btn-sm" onClick={closeOfficePc}>
            전원 끄기 [ESC]
          </button>
        </div>

        {/* Desktop App Dock */}
        <div className="pc-appbar">
          {visibleTabs.map((t) => (
            <button
              key={t.id}
              type="button"
              className={`pc-tab ${tab === t.id ? 'active' : ''}`}
              onClick={() => setTab(t.id)}
            >
              <span>{t.icon}</span>
              <span>{t.label}</span>
            </button>
          ))}
        </div>

        {/* OS Window Content */}
        <div className="pc-body">
          {/* 1. WHOLESALE ORDER -> PHYSICAL DELIVERY BOXES */}
          {tab === 'order' && (
            <>
              <div className="panel-card ai-box" style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', gap: 12 }}>
                <div style={{ fontSize: 12.5, lineHeight: 1.5 }}>
                  <strong>🚚 물리 배송 시스템:</strong> 여기서 발주하면 매장 왼쪽 <strong>[📦 배송 구역]</strong>에 박스가 도착합니다!
                  <br />
                  직접 걸어가 <strong>[E]로 박스를 들고 선반 앞에서 [E]</strong>를 눌러 진열해 보세요. (대기 박스: <strong>{state.deliveryBoxes.length}/6</strong>)
                </div>
                {state.deliveryBoxes.length > 0 && (
                  <button type="button" className="btn-primary" style={{ padding: '8px 12px', fontSize: 12 }} onClick={closeOfficePc}>
                    📦 박스 받으러 가기 →
                  </button>
                )}
              </div>

              {state.items.map((item) => (
                <div key={item.id} className="panel-card">
                  <div className="item-row-top">
                    <div>
                      <strong style={{ fontSize: 14 }}>{item.nameKo}</strong>{' '}
                      <span className={`tag-chip ${item.aiVisibility >= 0.6 ? 'ai' : 'local'}`}>
                        {item.aiVisibility >= 0.6
                          ? `📡 AI ${Math.round(item.aiVisibility * 100)}%`
                          : item.position === 'hidden_local'
                            ? '🌱 숨은 로컬'
                            : `AI ${Math.round(item.aiVisibility * 100)}%`}
                      </span>
                    </div>
                    <span style={{ fontSize: 12.5, fontWeight: 800 }}>
                      현재 재고: <strong style={{ color: item.stock <= 2 ? '#dc2626' : '#15803d' }}>{item.stock}개</strong>
                    </span>
                  </div>
                  <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: 8, fontSize: 12 }}>
                    <span style={{ color: '#57534e' }}>
                      도매가 ₩{item.currentWholesaleCost.toLocaleString()} · 판매가 ₩{item.playerPrice.toLocaleString()}
                    </span>
                    {pack.engineType !== 'space' ? (
                      <div style={{ display: 'flex', gap: 6 }}>
                        <button
                          type="button"
                          className="btn-sm active"
                          disabled={isDayAnimating}
                          onClick={() => orderBox(item.id, 5)}
                        >
                          📦 5개 박스 발주 (-₩{(item.currentWholesaleCost * 5).toLocaleString()})
                        </button>
                        <button
                          type="button"
                          className="btn-sm"
                          disabled={isDayAnimating}
                          onClick={() => orderBox(item.id, 10)}
                        >
                          📦 10개 박스 (-₩{(item.currentWholesaleCost * 10).toLocaleString()})
                        </button>
                      </div>
                    ) : (
                      <span className="tag-chip local">이용권 상품 (무한 재고)</span>
                    )}
                  </div>
                </div>
              ))}
            </>
          )}

          {/* 2. PRICING, SHELF SLOTS & INSPECTION */}
          {tab === 'price' && (
            <>
              {pack.engineType === 'space' && (
                <div className="panel-card" style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                  <div>
                    <strong>🧹 공간 쾌적도: {Math.round(state.comfortScore * 100)}%</strong>
                    <div style={{ fontSize: 11.5, color: '#57534e' }}>쾌적도가 높을수록 정기권 재계약률이 올라갑니다.</div>
                  </div>
                  <button type="button" className="btn-sm active" disabled={isDayAnimating} onClick={cleanSpaceFacility}>
                    시설 정비 (AP 1)
                  </button>
                </div>
              )}

              {state.items.map((item) => (
                <div key={item.id} className="panel-card">
                  <div className="item-row-top">
                    <div>
                      <strong>{item.nameKo}</strong>{' '}
                      <span className="tag-chip">
                        품질 {item.inspected ? `${Math.round(item.trueQuality * 100)}점` : `${Math.round(item.estimatedQualityRange[0] * 100)}~${Math.round(item.estimatedQualityRange[1] * 100)}점`}
                      </span>
                    </div>
                    {!item.inspected && pack.engineType === 'retail' && (
                      <button type="button" className="btn-sm" disabled={isDayAnimating} onClick={() => inspectItem(item.id)}>
                        🔍 검수 (AP 1)
                      </button>
                    )}
                  </div>

                  <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: 8, marginTop: 6 }}>
                    <div style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
                      <span style={{ fontSize: 12 }}>판매가:</span>
                      <button type="button" className="btn-sm" disabled={isDayAnimating} onClick={() => updateItemPrice(item.id, item.playerPrice - 500)}>
                        -500
                      </button>
                      <strong style={{ fontSize: 13 }}>₩{item.playerPrice.toLocaleString()}</strong>
                      <button type="button" className="btn-sm" disabled={isDayAnimating} onClick={() => updateItemPrice(item.id, item.playerPrice + 500)}>
                        +500
                      </button>
                    </div>
                    <div style={{ display: 'flex', gap: 4 }}>
                      {(['window', 'main', 'curation', 'none'] as ShelfSlot[]).map((slot) => (
                        <button
                          key={slot}
                          type="button"
                          className={`btn-sm ${item.shelfSlot === slot ? 'active' : ''}`}
                          disabled={isDayAnimating}
                          onClick={() => moveShelfSlot(item.id, slot)}
                        >
                          {slot === 'window' ? '쇼윈도' : slot === 'main' ? '메인' : slot === 'curation' ? '추천' : '보관'}
                        </button>
                      ))}
                    </div>
                  </div>
                </div>
              ))}
            </>
          )}

          {/* 3. KITCHEN SIGNATURE RECIPE */}
          {tab === 'recipe' && pack.engineType === 'kitchen' && (
            <>
              {pack.ingredients && (
                <div className="panel-card">
                  <div style={{ fontWeight: 800, fontSize: 13, marginBottom: 8 }}>🥩 식자재 등급 설정</div>
                  {pack.ingredients.map((ing) => (
                    <div key={ing.id} style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 6 }}>
                      <span style={{ fontSize: 12.5 }}>{ing.nameKo}</span>
                      <div style={{ display: 'flex', gap: 4 }}>
                        {ing.tiers.map((t) => (
                          <button
                            key={t.tier}
                            type="button"
                            className={`btn-sm ${state.ingredientTiers[ing.id] === t.tier ? 'active' : ''}`}
                            disabled={isDayAnimating}
                            onClick={() => setIngredientTier(ing.id, t.tier)}
                          >
                            {t.label}
                          </button>
                        ))}
                      </div>
                    </div>
                  ))}
                </div>
              )}

              <div className="panel-card">
                <div style={{ fontWeight: 800, fontSize: 13, marginBottom: 6 }}>✨ 시그니처 신메뉴 개발</div>
                {state.startupType === 'franchise' ? (
                  <p style={{ fontSize: 12, color: '#57534e', margin: 0 }}>
                    프랜차이즈 가맹점은 본사 표준 레시피 규정으로 신메뉴 개발이 제한됩니다.
                  </p>
                ) : (
                  <div style={{ display: 'flex', flexDirection: 'column', gap: 8 }}>
                    <input
                      type="text"
                      className="text-input"
                      placeholder="신메뉴 이름 (예: 골목 마늘간장 스페셜)"
                      value={recipeName}
                      onChange={(e) => setRecipeName(e.target.value)}
                    />
                    <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr 1fr', gap: 6 }}>
                      <select className="text-input" value={baseId} onChange={(e) => setBaseId(e.target.value)}>
                        {bases.map((c) => <option key={c.id} value={c.id}>{c.nameKo}</option>)}
                      </select>
                      <select className="text-input" value={accentId} onChange={(e) => setAccentId(e.target.value)}>
                        {accents.map((c) => <option key={c.id} value={c.id}>{c.nameKo}</option>)}
                      </select>
                      <select className="text-input" value={styleId} onChange={(e) => setStyleId(e.target.value)}>
                        {styles.map((c) => <option key={c.id} value={c.id}>{c.nameKo}</option>)}
                      </select>
                    </div>
                    <button
                      type="button"
                      className="btn-primary"
                      disabled={isDayAnimating}
                      onClick={() => createSignatureRecipe(baseId, accentId, styleId, recipeName || '사장님 시그니처')}
                    >
                      ✨ 신메뉴 출시하기 (AP 1)
                    </button>
                  </div>
                )}
              </div>
            </>
          )}

          {/* 4. GENRANK DYNAMIC MARKET HISTORY & FACTS */}
          {tab === 'market' && (
            <>
              <div className="panel-card ai-box">
                <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', gap: 8 }}>
                  <div>
                    <div style={{ fontWeight: 800, fontSize: 14, color: '#0369a1' }}>
                      📡 GenRank.com 동적 시장 리포트 ({state.activeEditionWeek})
                    </div>
                    <div style={{ fontSize: 11.5, color: '#334155', marginTop: 3 }}>
                      모드: <strong>{state.marketMode === 'historical_replay' ? '역사 재현 (1주=1영업일)' : '자유 경영'}</strong> ·
                      상태: <strong>{snap?.status ?? 'SIMULATION_FALLBACK'}</strong> ·
                      방법론: <strong>{state.activeMethodologyVersion}</strong> ·
                      🔒 Day {state.trendLockedDay} 트렌드 고정됨
                    </div>
                  </div>
                  <button
                    type="button"
                    className="btn-sm cyan"
                    disabled={syncingGenRank || isDayAnimating}
                    onClick={() => void syncLiveGenRank(true)}
                  >
                    {syncingGenRank ? '동기화 중...' : '🔄 상태 확인'}
                  </button>
                </div>
                {state.methodologyBreakNotice && (
                  <div style={{ marginTop: 8, padding: '6px 10px', borderRadius: 8, background: '#fef3c7', color: '#92400e', fontSize: 11.5, fontWeight: 700 }}>
                    {state.methodologyBreakNotice}
                  </div>
                )}
              </div>

              {/* Today's Locked Trend Rankings */}
              <div className="panel-card">
                <div style={{ fontWeight: 800, fontSize: 13, marginBottom: 8 }}>
                  🔥 Day {state.day} ({state.activeEditionWeek}) 상품별 AI 추천 영향도
                </div>
                <div style={{ display: 'flex', flexDirection: 'column', gap: 6 }}>
                  {sortedByAi.map((it, idx) => (
                    <div key={it.id} style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', fontSize: 12.5, padding: '5px 8px', borderRadius: 8, background: idx === 0 ? '#e0f2fe' : '#fff' }}>
                      <span>
                        <strong>#{idx + 1} {it.nameKo}</strong>
                        {it.trendMomentum > 0.12 && <span style={{ color: '#dc2626', marginLeft: 6, fontWeight: 800 }}>▲ 급상승</span>}
                        {it.trendMomentum < -0.12 && <span style={{ color: '#2563eb', marginLeft: 6, fontWeight: 800 }}>▼ 하락</span>}
                      </span>
                      <strong>AI {Math.round(it.aiVisibility * 100)}%</strong>
                    </div>
                  ))}
                </div>
              </div>

              {/* Chronological Weekly Timeline */}
              {snap && snap.historyWeeks.length > 0 && (
                <div className="panel-card">
                  <div style={{ fontWeight: 800, fontSize: 13, marginBottom: 8 }}>
                    📅 주차별 역사 타임라인 (영업일이 지나면 다음 주차로 전환!)
                  </div>
                  <div style={{ display: 'flex', flexWrap: 'wrap', gap: 6 }}>
                    {snap.historyWeeks.map((hw, wi) => (
                      <span
                        key={hw.weekStart}
                        className={`tag-chip ${wi === state.historicalWeekCursor ? 'ai' : ''}`}
                        style={{
                          padding: '5px 8px',
                          border: wi === state.historicalWeekCursor ? '1.5px solid #0284c7' : '1px solid #d6cbb8',
                        }}
                      >
                        Day {wi + 1}: {hw.weekStart} {wi === state.historicalWeekCursor ? '◀ 오늘' : ''}
                      </span>
                    ))}
                  </div>
                </div>
              )}

              {/* Unmodified GenRank Original Fact Panel */}
              {snap && (
                <div className="panel-card">
                  <div style={{ fontWeight: 800, fontSize: 12.5, marginBottom: 6 }}>
                    🧾 원문 데이터 참고 ({snap.sourceAttribution} · {snap.status})
                  </div>
                  <div style={{ fontSize: 11, color: '#57534e', marginBottom: 8 }}>
                    게임 속 매대는 100% 가상 브랜드이며, 아래는 시장 신호의 근거가 되는 기준 순위 참고 정보입니다.
                  </div>
                  <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 4, fontSize: 11.5 }}>
                    {snap.entries.slice(0, 6).map((en, idx) => (
                      <div key={idx} style={{ padding: '4px 6px', background: '#fff', borderRadius: 6 }}>
                        #{en.rank ?? '-'} {en.originalFact?.realBrandName ?? '미집계'} ({Math.round(en.aiVisibility * 100)}%)
                      </div>
                    ))}
                  </div>
                </div>
              )}
            </>
          )}

          {/* 5. STAFF HIRING */}
          {tab === 'staff' && (
            <>
              <div className="panel-card">
                <div style={{ fontWeight: 800, fontSize: 14, marginBottom: 4 }}>👷 진열 직원 (Stocker)</div>
                <p style={{ fontSize: 12, color: '#57534e', margin: '0 0 10px' }}>
                  매장 앞 배송 구역의 박스를 자동으로 선반에 입고합니다. (채용비 ₩280,000 · 일급 ₩36,000)
                </p>
                {state.staff.some((s) => s.role === 'stocker') ? (
                  <span className="tag-chip local">
                    ✅ 근무 중: {state.staff.find((s) => s.role === 'stocker')?.name} (숙련도 Lv.{state.staff.find((s) => s.role === 'stocker')?.skill})
                  </span>
                ) : (
                  <button type="button" className="btn-primary" disabled={isDayAnimating} onClick={() => hireStaff('stocker')}>
                    👷 진열 직원 채용 (-₩280,000)
                  </button>
                )}
              </div>

              <div className="panel-card">
                <div style={{ fontWeight: 800, fontSize: 14, marginBottom: 4 }}>🧑‍💼 계산 직원 (Cashier)</div>
                <p style={{ fontSize: 12, color: '#57534e', margin: '0 0 10px' }}>
                  계산대에 상주하며 손님 바코드 결제를 자동으로 처리합니다. (채용비 ₩320,000 · 일급 ₩42,000)
                </p>
                {state.staff.some((s) => s.role === 'cashier') ? (
                  <span className="tag-chip ai">
                    ✅ 근무 중: {state.staff.find((s) => s.role === 'cashier')?.name} (숙련도 Lv.{state.staff.find((s) => s.role === 'cashier')?.skill})
                  </span>
                ) : (
                  <button type="button" className="btn-primary" disabled={isDayAnimating} onClick={() => hireStaff('cashier')}>
                    🧑‍💼 계산 직원 채용 (-₩320,000)
                  </button>
                )}
              </div>
            </>
          )}

          {/* 6. INTERIOR & FURNITURE BUILD MODE */}
          {tab === 'decor' && (
            <>
              <div className="panel-card ai-box" style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', gap: 10, flexWrap: 'wrap' }}>
                <div style={{ fontSize: 12 }}>
                  <strong>🛠️ 매장 바닥 직접 배치 모드:</strong> 버튼을 누르면 PC가 닫히고 매장 격자에서 매대·계산대·소품을 직접 옮길 수 있습니다!
                </div>
                <div style={{ display: 'flex', gap: 6 }}>
                  <button
                    type="button"
                    className="btn-primary"
                    style={{ padding: '8px 12px', fontSize: 12 }}
                    disabled={isDayAnimating}
                    onClick={() => setBuildTool({ mode: 'move' })}
                  >
                    ↔️ 매대·가구 위치 옮기기
                  </button>
                  <button
                    type="button"
                    className="btn-sm"
                    disabled={isDayAnimating}
                    onClick={() => setBuildTool({ mode: 'remove' })}
                  >
                    🧹 철거 모드
                  </button>
                </div>
              </div>

              <div className="panel-card">
                <div style={{ fontWeight: 800, fontSize: 13, marginBottom: 8 }}>🎨 바닥·벽지 테마</div>
                <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 8 }}>
                  {FLOOR_THEMES.map((th) => {
                    const owned = state.layout.unlockedThemes.includes(th.id);
                    const active = state.layout.floorTheme === th.id;
                    return (
                      <button
                        key={th.id}
                        type="button"
                        className={`btn-sm ${active ? 'active' : ''}`}
                        style={{ textAlign: 'left', padding: 10 }}
                        disabled={isDayAnimating}
                        onClick={() => selectFloorTheme(th.id)}
                      >
                        <div><strong>{th.nameKo}</strong></div>
                        <div style={{ fontSize: 10.5, opacity: 0.85 }}>
                          {active ? '적용 중' : owned ? '보유 (무료 변경)' : `₩${th.cost.toLocaleString()}`}
                        </div>
                      </button>
                    );
                  })}
                </div>
              </div>

              <div className="panel-card">
                <div style={{ fontWeight: 800, fontSize: 13, marginBottom: 8 }}>🪑 새 진열대 · 인테리어 설치</div>
                <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 8 }}>
                  {DECOR_CATALOG.map((d) => (
                    <button
                      key={d.id}
                      type="button"
                      className="panel-card"
                      style={{ textAlign: 'left', cursor: 'pointer', background: '#fff' }}
                      disabled={isDayAnimating}
                      onClick={() => setBuildTool({ mode: 'place', defId: d.id })}
                    >
                      <div style={{ fontWeight: 800, fontSize: 12.5 }}>
                        {d.icon} {d.nameKo}
                      </div>
                      <div style={{ fontSize: 11, color: '#57534e', margin: '3px 0' }}>{d.description}</div>
                      <strong style={{ fontSize: 11.5, color: '#b8522d' }}>₩{d.cost.toLocaleString()} → 바닥 배치</strong>
                    </button>
                  ))}
                </div>
              </div>
            </>
          )}

          {/* 7. EQUIPMENT & EXPANSION */}
          {tab === 'growth' && (
            <>
              <div className="panel-card">
                <div style={{ fontWeight: 800, fontSize: 13, marginBottom: 8 }}>⚙️ 업종 핵심 설비</div>
                {pack.equipments.map((eq) => {
                  const lvl = state.equipmentLevels[eq.id] ?? 1;
                  const nextCost = Math.round(eq.baseUpgradeCost * 1.9 * Math.pow(1.85, lvl - 1));
                  return (
                    <div key={eq.id} style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 8 }}>
                      <div>
                        <strong style={{ fontSize: 12.5 }}>{eq.nameKo} (Lv.{lvl}/{eq.maxLevel})</strong>
                        <div style={{ fontSize: 11, color: '#57534e' }}>{eq.description}</div>
                      </div>
                      <button
                        type="button"
                        className="btn-sm active"
                        disabled={isDayAnimating || lvl >= eq.maxLevel}
                        onClick={() => buyEquipmentUpgrade(eq.id)}
                      >
                        {lvl >= eq.maxLevel ? 'MAX' : `강화 ₩${nextCost.toLocaleString()}`}
                      </button>
                    </div>
                  );
                })}
              </div>

              <div className="panel-card">
                <div style={{ fontWeight: 800, fontSize: 13, marginBottom: 8 }}>🔓 세부 카테고리 코너 해금</div>
                {pack.subCategories.map((sc) => {
                  const unlocked = state.unlockedSubCategoryIds.includes(sc.id);
                  const cost = Math.round(sc.unlockCost * 1.75);
                  return (
                    <div key={sc.id} style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 6 }}>
                      <span style={{ fontSize: 12.5 }}>
                        {unlocked ? '✓ ' : '🔒 '}
                        {sc.nameKo} (평판 ★{sc.requiredReputation})
                      </span>
                      {!unlocked && (
                        <button type="button" className="btn-sm" disabled={isDayAnimating} onClick={() => unlockSubCat(sc.id)}>
                          개설 ₩{cost.toLocaleString()}
                        </button>
                      )}
                    </div>
                  );
                })}
              </div>

              {state.growthBranch.chosen === 'none' && (
                <div className="panel-card">
                  <div style={{ fontWeight: 800, fontSize: 13, marginBottom: 6 }}>
                    🚀 중후반 사업 확장 (투자금 ₩{Math.round(pack.startingCapital * 0.58).toLocaleString()})
                  </div>
                  <div style={{ display: 'flex', flexDirection: 'column', gap: 6 }}>
                    <button type="button" className="btn-sm" disabled={isDayAnimating} onClick={() => pickGrowthBranch('flagship')}>
                      🏛️ 본점 플래그십 심화 (평판·전문성 대폭 상승)
                    </button>
                    <button type="button" className="btn-sm" disabled={isDayAnimating} onClick={() => pickGrowthBranch('franchise_2nd')}>
                      🏪 2호점 출점 (매일 고정 지점 수익 발생)
                    </button>
                    <div style={{ display: 'flex', gap: 6 }}>
                      <select className="text-input" value={annexSectorId} onChange={(e) => setAnnexSectorId(e.target.value)}>
                        {ALL_SECTOR_PACKS.filter((p) => p.id !== pack.id).map((p) => (
                          <option key={p.id} value={p.id}>{p.nameKo}</option>
                        ))}
                      </select>
                      <button type="button" className="btn-sm active" disabled={isDayAnimating} onClick={() => pickGrowthBranch('new_sector_annex', annexSectorId)}>
                        별관 도전
                      </button>
                    </div>
                  </div>
                </div>
              )}
            </>
          )}

          {/* 8. CITIZENS / REGULARS NOTEBOOK */}
          {tab === 'citizens' && (
            <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 8 }}>
              {[...state.citizens]
                .sort((a, b) => b.shopTrust - a.shopTrust)
                .slice(0, 12)
                .map((cit) => (
                  <div key={cit.id} className="panel-card">
                    <div style={{ display: 'flex', justifyContent: 'space-between', fontSize: 12.5, fontWeight: 800 }}>
                      <span>{cit.isRegular ? '⭐ ' : '🧑 '}{cit.name}</span>
                      <span className="tag-chip ai">{GENRANK_KO_SURFACES[cit.preferredAi]?.nameKo}</span>
                    </div>
                    <div style={{ fontSize: 11, color: '#57534e', marginTop: 4 }}>
                      신뢰 {Math.round(cit.shopTrust * 100)} · AI의존 {Math.round(cit.aiDependency * 100)}% · 방문 {cit.visits}회
                    </div>
                  </div>
                ))}
            </div>
          )}
        </div>
      </div>
    </div>
  );
}
