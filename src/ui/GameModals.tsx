import { useGameStore } from '../store/gameStore.ts';

export function GameModals() {
  const state = useGameStore((s) => s.state);
  const lastReceipt = useGameStore((s) => s.lastReceipt);
  const closeReceiptModal = useGameStore((s) => s.closeReceiptModal);
  const curationModalOpen = useGameStore((s) => s.curationModalOpen);
  const setCurationModalOpen = useGameStore((s) => s.setCurationModalOpen);
  const selectedCurations = useGameStore((s) => s.selectedCurations);
  const queueCuration = useGameStore((s) => s.queueCuration);
  const chooseSocialEventOption = useGameStore((s) => s.chooseSocialEventOption);
  const continueEndless = useGameStore((s) => s.continueEndless);
  const goToWizard = useGameStore((s) => s.goToWizard);

  if (!state) return null;

  // 1. Daily Closing Paper Receipt Modal
  if (lastReceipt) {
    return (
      <div className="modal-backdrop">
        <div className="modal-card">
          <div style={{ textAlign: 'center', marginBottom: 14 }}>
            <div style={{ fontSize: 12, color: '#78716c', fontWeight: 700 }}>
              {state.shopName} · 일일 마감 영수증
            </div>
            <h2 style={{ margin: '4px 0', fontSize: 22 }}>
              Day {lastReceipt.day} 영업 마감 정산
            </h2>
          </div>

          <div className="receipt-paper">
            <div className="receipt-line">
              <span>방문객 / 실제 구매</span>
              <strong>
                {lastReceipt.visitors}명 방문 → {lastReceipt.buyers}명 구매
              </strong>
            </div>
            {lastReceipt.passersByIgnored > 0 && (
              <div className="receipt-line" style={{ color: '#0369a1' }}>
                <span>📡 "AI 목록에 없네" 스쳐 지나간 행인</span>
                <strong>{lastReceipt.passersByIgnored}명</strong>
              </div>
            )}
            <div className="receipt-line">
              <span>판매 구성 (AI 유입 vs 단골·로컬)</span>
              <span>
                📡 {lastReceipt.aiDrivenSales}건 · ♥ {lastReceipt.organicRegularSales}건
              </span>
            </div>
            <div className="receipt-line">
              <span>본점 매출</span>
              <span>+₩{lastReceipt.grossRevenue.toLocaleString()}</span>
            </div>
            {lastReceipt.branchRevenue > 0 && (
              <div className="receipt-line">
                <span>2호점·정기구독 수익</span>
                <span>+₩{lastReceipt.branchRevenue.toLocaleString()}</span>
              </div>
            )}
            <div className="receipt-line">
              <span>임대료 + 인건비</span>
              <span>-₩{(lastReceipt.rentCost + lastReceipt.staffCost).toLocaleString()}</span>
            </div>
            {lastReceipt.royaltyCost > 0 && (
              <div className="receipt-line">
                <span>프랜차이즈 로열티</span>
                <span>-₩{lastReceipt.royaltyCost.toLocaleString()}</span>
              </div>
            )}
            {lastReceipt.spoilageLoss > 0 && (
              <div className="receipt-line" style={{ color: '#dc2626' }}>
                <span>신선도 폐기 / 악성재고 손실</span>
                <span>-₩{lastReceipt.spoilageLoss.toLocaleString()}</span>
              </div>
            )}
            <div className="receipt-line total">
              <span>오늘 순이익</span>
              <span style={{ color: lastReceipt.netProfit >= 0 ? '#15803d' : '#dc2626' }}>
                {lastReceipt.netProfit >= 0 ? '+' : ''}₩{lastReceipt.netProfit.toLocaleString()}
              </span>
            </div>
          </div>

          {lastReceipt.topReviews.length > 0 && (
            <div style={{ marginTop: 14 }}>
              <div style={{ fontSize: 12, fontWeight: 800, marginBottom: 6 }}>💬 오늘의 손님 한줄 반응</div>
              <div style={{ display: 'flex', flexDirection: 'column', gap: 6 }}>
                {lastReceipt.topReviews.map((rv, idx) => (
                  <div
                    key={idx}
                    className="panel-card"
                    style={{
                      padding: '8px 10px',
                      fontSize: 12,
                      borderLeft: `4px solid ${rv.tone === 'positive' ? '#16a34a' : rv.tone === 'negative' ? '#dc2626' : '#a8a29e'}`,
                    }}
                  >
                    <strong>{rv.citizenName}:</strong> {rv.text}
                  </div>
                ))}
              </div>
            </div>
          )}

          <button
            type="button"
            className="btn-primary"
            style={{ width: '100%', marginTop: 16 }}
            onClick={closeReceiptModal}
          >
            다음 영업일로 진행 →
          </button>
        </div>
      </div>
    );
  }

  // 2. Social Dilemma Event Modal
  if (state.pendingEvent) {
    const evt = state.pendingEvent;
    return (
      <div className="modal-backdrop">
        <div className="modal-card">
          <span className="tag-chip ai">📰 도시 사회 사건 · Day {evt.day}</span>
          <h2 style={{ margin: '10px 0 8px', fontSize: 20 }}>{evt.title}</h2>
          <p style={{ fontSize: 14, lineHeight: 1.65, color: '#292524', marginBottom: 18 }}>
            {evt.body}
          </p>

          <div style={{ display: 'flex', flexDirection: 'column', gap: 10 }}>
            {evt.choices.map((ch) => (
              <button
                key={ch.id}
                type="button"
                className="panel-card"
                style={{ textAlign: 'left', cursor: 'pointer', borderWidth: 1.5 }}
                onClick={() => chooseSocialEventOption(ch.id)}
              >
                <div style={{ fontWeight: 800, fontSize: 14, marginBottom: 4 }}>{ch.label}</div>
                <div style={{ fontSize: 12, color: '#57534e' }}>{ch.description}</div>
              </button>
            ))}
          </div>
        </div>
      </div>
    );
  }

  // 3. Multi-Ending & Endless Mode Modal
  if (state.ending) {
    const end = state.ending;
    return (
      <div className="modal-backdrop">
        <div className="modal-card">
          <span className="tag-chip local">🏁 도시 상권 결산 리포트 · Day {end.dayReached}</span>
          <h2 style={{ margin: '10px 0 4px', fontSize: 24 }}>{end.titleKo}</h2>
          <p style={{ margin: '0 0 14px', fontSize: 14, fontWeight: 700, color: '#7c5832' }}>
            {end.subtitleKo}
          </p>
          <p style={{ fontSize: 14, lineHeight: 1.7, color: '#292524', marginBottom: 16 }}>
            {end.epilogueKo}
          </p>

          <div className="receipt-paper" style={{ marginBottom: 18 }}>
            <div className="receipt-line">
              <span>최종 보유 자금</span>
              <strong>₩{end.finalCash.toLocaleString()}</strong>
            </div>
            <div className="receipt-line">
              <span>최종 평판 / 확보 단골</span>
              <strong>
                ★{end.finalReputation} / {end.regularCount}명
              </strong>
            </div>
            <div className="receipt-line">
              <span>📡 AI 가시성 vs ♥ 단골 애정</span>
              <strong>
                {end.aiVisibilityMeter}점 vs {end.belovedMeter}점
              </strong>
            </div>
            <div className="receipt-line">
              <span>도시 다양성 지수</span>
              <strong>{end.cityDiversityIndex} / 100</strong>
            </div>
          </div>

          <div style={{ display: 'flex', flexDirection: 'column', gap: 10 }}>
            {end.canContinueEndless && (
              <button type="button" className="btn-primary" onClick={continueEndless}>
                🌟 이 도시에서 계속 경영하기 (무한 확장 모드)
              </button>
            )}
            <button type="button" className="btn-secondary" onClick={goToWizard}>
              🏪 새로운 업종으로 다시 창업하기 (29개 업종)
            </button>
          </div>
        </div>
      </div>
    );
  }

  // 4. Owner Curation Dialog Modal
  if (curationModalOpen) {
    const displayed = state.items.filter((i) => i.shelfSlot !== 'none' && i.stock > 0);
    return (
      <div className="modal-backdrop">
        <div className="modal-card">
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 10 }}>
            <h2 style={{ margin: 0, fontSize: 18 }}>💬 점주 한마디 추천 (큐레이션)</h2>
            <button type="button" className="btn-sm" onClick={() => setCurationModalOpen(false)}>
              닫기 ✕
            </button>
          </div>
          <p style={{ fontSize: 12, color: '#57534e', margin: '0 0 12px' }}>
            어제 고민하다 돌아간 손님들에게 오늘 추천할 상품을 골라두세요! 숨은 로컬 상품이 취향에 맞으면 단골로 빠르게 전환됩니다.
          </p>

          {state.curationQueue.length === 0 ? (
            <div className="panel-card" style={{ fontSize: 13 }}>
              현재 대기 중인 고민 손님이 없습니다. 영업을 진행하면 고민 손님이 찾아옵니다!
            </div>
          ) : (
            <div style={{ display: 'flex', flexDirection: 'column', gap: 10 }}>
              {state.curationQueue.map((opp) => (
                <div key={opp.id} className="panel-card">
                  <div style={{ fontWeight: 800, fontSize: 13, marginBottom: 4 }}>
                    🧑 {opp.citizenName} — "{opp.hintText}"
                  </div>
                  <div style={{ display: 'flex', flexWrap: 'wrap', gap: 6 }}>
                    {displayed.slice(0, 4).map((it) => (
                      <button
                        key={it.id}
                        type="button"
                        className={`btn-sm ${selectedCurations[opp.citizenId] === it.id ? 'active' : ''}`}
                        onClick={() => queueCuration(opp.citizenId, it.id)}
                      >
                        {it.aiVisibility < 0.35 ? '🌱 ' : '📡 '}
                        {it.nameKo}
                      </button>
                    ))}
                  </div>
                </div>
              ))}
            </div>
          )}
        </div>
      </div>
    );
  }

  return null;
}
