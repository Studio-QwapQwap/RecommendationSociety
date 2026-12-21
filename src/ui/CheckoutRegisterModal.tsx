import { useEffect, useMemo, useState } from 'react';
import { useGameStore } from '../store/gameStore.ts';
import { soundEngine } from '../audio/soundEngine.ts';

function computeTenderedCash(price: number): number {
  if (price <= 5000) return 10000;
  if (price <= 10000) return 10000;
  if (price <= 20000) return 20000;
  if (price <= 50000) return 50000;
  return Math.ceil(price / 10000) * 10000;
}

export function CheckoutRegisterModal() {
  const checkoutRegisterOpen = useGameStore((s) => s.checkoutRegisterOpen);
  const setCheckoutRegisterOpen = useGameStore((s) => s.setCheckoutRegisterOpen);
  const livePlayback = useGameStore((s) => s.livePlayback);
  const completeCheckoutForHead = useGameStore((s) => s.completeCheckoutForHead);

  const head = livePlayback?.pendingCheckoutQueue[0] ?? null;
  const [scanned, setScanned] = useState(false);
  const [givenChange, setGivenChange] = useState(0);

  // Reset per-customer state when next shopper steps up
  useEffect(() => {
    setScanned(false);
    setGivenChange(0);
  }, [head?.id]);

  // Spacebar shortcut to scan barcode quickly
  useEffect(() => {
    if (!checkoutRegisterOpen || !head) return;
    const onKey = (e: KeyboardEvent) => {
      if (e.code === 'Escape') {
        setCheckoutRegisterOpen(false);
      } else if (e.code === 'Space' && !scanned) {
        e.preventDefault();
        soundEngine.playBarcodeBeep();
        setScanned(true);
      }
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [checkoutRegisterOpen, head, scanned, setCheckoutRegisterOpen]);

  const paymentMethod = useMemo<'card' | 'cash'>(() => {
    if (!head) return 'card';
    // Deterministic alternating card/cash based on event id hash
    let h = 0;
    for (let i = 0; i < head.id.length; i++) h = (h * 31 + head.id.charCodeAt(i)) % 97;
    return h % 2 === 0 ? 'cash' : 'card';
  }, [head]);

  if (!checkoutRegisterOpen || !livePlayback || !head) return null;

  const price = head.price ?? 0;
  const currentStock = head.itemId ? (livePlayback.liveStockByItemId[head.itemId] ?? 0) : 0;
  const tendered = computeTenderedCash(price);
  const requiredChange = Math.max(0, tendered - price);
  const changeExact = givenChange === requiredChange;
  const tipBonus = Math.max(500, Math.round(price * 0.05));

  const handleScan = () => {
    if (scanned) return;
    soundEngine.playBarcodeBeep();
    setScanned(true);
  };

  const handleComplete = () => {
    completeCheckoutForHead(true);
  };

  return (
    <div className="modal-backdrop" style={{ zIndex: 55 }}>
      <div className="pos-modal">
        <div className="pos-header">
          <div>
            <span className="pos-led">● POS LIVE</span>
            <h2 style={{ margin: '2px 0 0', fontSize: 17, color: '#f8fafc' }}>
              💳 계산대 스캐너 ({livePlayback.pendingCheckoutQueue.length}명 대기 중)
            </h2>
          </div>
          <button
            type="button"
            className="btn-sm"
            onClick={() => setCheckoutRegisterOpen(false)}
          >
            잠시 닫기 [ESC]
          </button>
        </div>

        <div className="pos-body">
          {/* Customer & Item Conveyor Card */}
          <div className="pos-conveyor">
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 8 }}>
              <strong style={{ fontSize: 14 }}>
                🧑 {head.citizenName} {head.isRegular ? '⭐ 단골' : ''}
              </strong>
              <span className="tag-chip ai">
                {paymentMethod === 'cash' ? '💵 현금 결제' : '💳 카드 결제'}
              </span>
            </div>

            <div className={`pos-item-box ${scanned ? 'scanned' : ''}`}>
              <div>
                <div style={{ fontWeight: 800, fontSize: 15 }}>{head.itemName ?? '선택 상품'}</div>
                <div style={{ fontSize: 12, color: '#57534e', marginTop: 2 }}>
                  현재 진열 재고: <strong>{currentStock}개</strong> → 계산 후 <strong>{Math.max(0, currentStock - 1)}개</strong>
                </div>
              </div>
              <div style={{ textAlign: 'right' }}>
                <div style={{ fontSize: 18, fontWeight: 900, color: '#1c1917' }}>
                  ₩{price.toLocaleString()}
                </div>
                <div style={{ fontSize: 11, color: '#15803d', fontWeight: 700 }}>
                  직접응대 보너스 +₩{tipBonus.toLocaleString()}
                </div>
              </div>
            </div>

            <button
              type="button"
              className={scanned ? 'btn-secondary' : 'btn-cyan'}
              style={{ width: '100%', marginTop: 10, padding: '12px 16px', fontSize: 14 }}
              onClick={handleScan}
              disabled={scanned}
            >
              {scanned ? '✅ 삐빅! 바코드 스캔 완료' : '🔦 바코드 스캔하기 (클릭 또는 Space)'}
            </button>
          </div>

          {/* Step 2: Payment & Change Keypad */}
          <div className="pos-terminal" style={{ opacity: scanned ? 1 : 0.48 }}>
            <div className="pos-lcd">
              <div style={{ display: 'flex', justifyContent: 'space-between' }}>
                <span>결제 금액</span>
                <strong>₩{price.toLocaleString()}</strong>
              </div>
              {paymentMethod === 'cash' && (
                <>
                  <div style={{ display: 'flex', justifyContent: 'space-between' }}>
                    <span>받은 현금</span>
                    <strong>₩{tendered.toLocaleString()}</strong>
                  </div>
                  <div style={{ display: 'flex', justifyContent: 'space-between', color: '#fde047' }}>
                    <span>거스름돈</span>
                    <strong>
                      ₩{givenChange.toLocaleString()} / ₩{requiredChange.toLocaleString()}
                    </strong>
                  </div>
                </>
              )}
            </div>

            {paymentMethod === 'card' ? (
              <button
                type="button"
                className="btn-primary"
                style={{ width: '100%', marginTop: 12, background: '#16a34a' }}
                disabled={!scanned}
                onClick={handleComplete}
              >
                💳 카드 단말기 승인 (+₩{(price + tipBonus).toLocaleString()})
              </button>
            ) : (
              <div style={{ marginTop: 10 }}>
                <div style={{ fontSize: 11.5, color: '#57534e', marginBottom: 6, fontWeight: 700 }}>
                  거스름돈 지폐·동전을 클릭해 맞춰주세요:
                </div>
                <div className="pos-bill-grid">
                  {[10000, 5000, 1000, 500, 100].map((val) => (
                    <button
                      key={val}
                      type="button"
                      className="btn-sm"
                      disabled={!scanned}
                      onClick={() => {
                        soundEngine.playClick();
                        setGivenChange((g) => g + val);
                      }}
                    >
                      +₩{val.toLocaleString()}
                    </button>
                  ))}
                  <button
                    type="button"
                    className="btn-sm"
                    disabled={!scanned}
                    onClick={() => setGivenChange(0)}
                  >
                    초기화
                  </button>
                  <button
                    type="button"
                    className="btn-sm cyan"
                    disabled={!scanned}
                    onClick={() => {
                      soundEngine.playClick();
                      setGivenChange(requiredChange);
                    }}
                  >
                    정확히 맞추기
                  </button>
                </div>

                <button
                  type="button"
                  className="btn-primary"
                  style={{ width: '100%', marginTop: 12, background: changeExact ? '#16a34a' : '#78716c' }}
                  disabled={!scanned || !changeExact}
                  onClick={handleComplete}
                >
                  {changeExact
                    ? `💵 거스름돈 지급 및 결제 완료 (+₩${(price + tipBonus).toLocaleString()})`
                    : `거스름돈 ₩${requiredChange.toLocaleString()}을 맞춰주세요`}
                </button>
              </div>
            )}
          </div>
        </div>
      </div>
    </div>
  );
}
