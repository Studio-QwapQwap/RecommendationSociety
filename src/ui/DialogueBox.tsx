import { useEffect } from 'react';
import { GENRANK_KO_SURFACES } from '../sim/genrank.ts';
import type { CustomerConsultPrompt, SocialEvent } from '../sim/types.ts';

interface ConsultDialogueProps {
  kind: 'consult';
  consult: CustomerConsultPrompt;
  onAskPurpose: () => void;
  onChooseConsult: (choice: 'sell_ai' | 'recommend_hidden' | 'take_reservation') => void;
  onClose: () => void;
}

interface EventDialogueProps {
  kind: 'event';
  event: SocialEvent;
  onChooseEvent: (choiceId: string) => void;
}

type DialogueBoxProps = ConsultDialogueProps | EventDialogueProps;

const ARCHETYPE_BADGE: Record<string, { label: string; shirt: string }> = {
  ai_devotee: { label: 'AI 맹신형', shirt: '#0284c7' },
  trend_chaser: { label: '유행 추종형', shirt: '#6366f1' },
  rational: { label: '합리 소비형', shirt: '#475569' },
  taste_driven: { label: '취향 중심형', shirt: '#d96b43' },
  regular: { label: '단골 손님', shirt: '#d97706' },
  explorer: { label: '탐험형', shirt: '#4d7c0f' },
};

function PortraitAvatar({ shirt, isAiPhone, icon }: { shirt: string; isAiPhone?: boolean; icon?: string }) {
  return (
    <div className="dlg-portrait">
      {icon ? (
        <span style={{ fontSize: 42 }}>{icon}</span>
      ) : (
        <svg viewBox="0 0 80 88" width="74" height="82" aria-hidden="true">
          <rect x="0" y="0" width="80" height="88" rx="12" fill="#f6f1e7" />
          <path d="M16 86 C16 62, 64 62, 64 86 Z" fill={shirt} stroke="#1c1917" strokeWidth="2.5" />
          <circle cx="40" cy="38" r="19" fill="#fde68a" stroke="#1c1917" strokeWidth="2.5" />
          <ellipse cx="40" cy="22" rx="18" ry="8" fill="#292524" />
          <circle cx="33" cy="38" r="2.6" fill="#1c1917" />
          <circle cx="47" cy="38" r="2.6" fill="#1c1917" />
          <path d="M35 47 Q40 51 45 47" fill="none" stroke="#1c1917" strokeWidth="2" strokeLinecap="round" />
          {isAiPhone && (
            <rect x="54" y="48" width="14" height="20" rx="3" fill="#00e5ff" stroke="#0369a1" strokeWidth="2" />
          )}
        </svg>
      )}
    </div>
  );
}

/**
 * Discounty-inspired RPG Bottom Portrait Dialogue Box
 * Handles live in-shop Customer Consultations & Social Dilemma Events with 1-4 keyboard hotkeys.
 */
export function DialogueBox(props: DialogueBoxProps) {
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (props.kind === 'consult') {
        if (e.key === '1' && !props.consult.purposeRevealed) props.onAskPurpose();
        else if (e.key === '2' && props.consult.requestedInStock) props.onChooseConsult('sell_ai');
        else if (e.key === '3' && props.consult.hiddenAltItemId) props.onChooseConsult('recommend_hidden');
        else if (e.key === '4') props.onChooseConsult('take_reservation');
      } else {
        const idx = Number(e.key) - 1;
        if (idx >= 0 && idx < props.event.choices.length) {
          props.onChooseEvent(props.event.choices[idx].id);
        }
      }
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [props]);

  if (props.kind === 'consult') {
    const { consult } = props;
    const badge = ARCHETYPE_BADGE[consult.archetype] ?? { label: '손님', shirt: '#57534e' };
    const aiName = GENRANK_KO_SURFACES[consult.preferredAi]?.nameKo ?? 'AI';

    return (
      <div className="dlg-backdrop">
        <div className="dlg-box">
          <PortraitAvatar
            shirt={badge.shirt}
            isAiPhone={consult.archetype === 'ai_devotee' || consult.archetype === 'trend_chaser'}
          />

          <div className="dlg-content">
            <div className="dlg-speaker-row">
              <span className="dlg-name">{consult.citizenName}</span>
              <span className="tag-chip ai">
                {badge.label} · {aiName} 이용
              </span>
              <span className="tag-chip">예산 ₩{consult.budget.toLocaleString()}</span>
            </div>

            <p className="dlg-speech">
              "사장님, 오늘 <strong>{aiName}</strong>에서 1위로 추천해 준{' '}
              <strong>「{consult.requestedItemName}」</strong> 사러 왔는데요!
              {!consult.requestedInStock ? ' 혹시 지금 매대에 있나요?' : ' 바로 살 수 있을까요?'}"
            </p>

            {consult.purposeRevealed && (
              <div className="dlg-hint">
                <strong>💬 손님의 진짜 속마음:</strong> "{consult.purposeHint}"
              </div>
            )}

            <div className="dlg-choices">
              {!consult.purposeRevealed && (
                <button type="button" className="dlg-choice-btn" onClick={props.onAskPurpose}>
                  <span className="dlg-key">1</span>
                  <div>
                    <strong>🔍 사용 목적을 먼저 물어본다</strong>
                    <small>손님의 진짜 취향과 필요를 파악해 추천 설득률을 높입니다</small>
                  </div>
                </button>
              )}

              <button
                type="button"
                className="dlg-choice-btn"
                disabled={!consult.requestedInStock}
                onClick={() => props.onChooseConsult('sell_ai')}
              >
                <span className="dlg-key">2</span>
                <div>
                  <strong>
                    📡 「{consult.requestedItemName}」 그대로 판매한다
                    {!consult.requestedInStock ? ' (품절)' : ''}
                  </strong>
                  <small>AI 추천 수요에 바로 응대합니다 (재고 -1 · 즉시 매출)</small>
                </div>
              </button>

              {consult.hiddenAltItemId && consult.hiddenAltItemName && (
                <button
                  type="button"
                  className="dlg-choice-btn highlight"
                  onClick={() => props.onChooseConsult('recommend_hidden')}
                >
                  <span className="dlg-key">3</span>
                  <div>
                    <strong>🌱 숨은 보석 「{consult.hiddenAltItemName}」을(를) 추천한다</strong>
                    <small>취향에 맞으면 단골 전환 & 입소문 상승 (AI 맹신형은 목적을 먼저 물어보세요!)</small>
                  </div>
                </button>
              )}

              <button
                type="button"
                className="dlg-choice-btn"
                onClick={() => props.onChooseConsult('take_reservation')}
              >
                <span className="dlg-key">4</span>
                <div>
                  <strong>📝 다음 입고 예약 주문을 받아둔다</strong>
                  <small>재고가 없거나 고민할 때 신뢰도와 매장 평판을 높입니다</small>
                </div>
              </button>
            </div>
          </div>
        </div>
      </div>
    );
  }

  // Social Dilemma Event in RPG Dialogue Box style!
  const { event } = props;
  return (
    <div className="dlg-backdrop">
      <div className="dlg-box event-mode">
        <PortraitAvatar shirt="#0284c7" icon="📰" />
        <div className="dlg-content">
          <div className="dlg-speaker-row">
            <span className="dlg-name">{event.title}</span>
            <span className="tag-chip ai">도시 사회 사건 · Day {event.day}</span>
          </div>
          <p className="dlg-speech">{event.body}</p>
          <div className="dlg-choices">
            {event.choices.map((ch, idx) => (
              <button
                key={ch.id}
                type="button"
                className="dlg-choice-btn"
                onClick={() => props.onChooseEvent(ch.id)}
              >
                <span className="dlg-key">{idx + 1}</span>
                <div>
                  <strong>{ch.label}</strong>
                  <small>{ch.description}</small>
                </div>
              </button>
            ))}
          </div>
        </div>
      </div>
    </div>
  );
}
