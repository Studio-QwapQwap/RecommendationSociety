import type {
  EndingId,
  EndingResult,
  GameState,
  QuarterlyChronicle,
  SectorPack,
  SocialEvent,
} from './types.ts';

/**
 * Generates 12 witty, balanced, sector-templated social dilemma events that adapt
 * to ANY of the 29 sectors while satirizing extreme AI-recommendation over-dependency
 * (without demonizing AI itself!).
 */
export function maybeTriggerSocialEvent(state: GameState, pack: SectorPack): SocialEvent | null {
  if (state.pendingEvent) return state.pendingEvent;

  const topAiItem = [...state.items].sort((a, b) => b.aiVisibility - a.aiVisibility)[0];
  const hiddenItem = [...state.items].sort((a, b) => a.aiVisibility - b.aiVisibility)[0];
  const topName = topAiItem?.nameKo ?? '인기 1위 상품';
  const hiddenName = hiddenItem?.nameKo ?? '숨은 로컬 상품';
  const regularCount = state.citizens.filter((c) => c.isRegular).length;
  const seen = (id: string) => state.triggeredEventIds.includes(id);

  // 1. Day 2: First-week reality check — Hyper-Trend Viral Surge ("빠바바바박!")
  if (state.day === 2 && !seen('evt_hyper_boom')) {
    return {
      id: 'evt_hyper_boom',
      day: state.day,
      category: 'hyper_trend',
      title: `⚡ [속보] "${topName}", AI 6곳 추천 1위 싹쓸이!`,
      body: `어젯밤 주요 AI 서비스들의 답변에 "${topName}"이 나란히 1위로 등장했습니다. 아침부터 거리 전광판이 시안색으로 점멸하며 ${pack.nameKo} 앞이 술렁입니다. 다만 이 도시의 유행은 빠바바바박 떴다가 며칠 만에 훅 식기로 악명 높습니다.`,
      choices: [
        {
          id: 'surf_wave',
          label: '파도에 올라탄다! 대량 특가 프로모션',
          description: '단기 AI 가시성·방문객 폭증, 하지만 과잉 재고·순위 급락 위험 증가',
          cashDelta: -Math.round(pack.startingCapital * 0.04),
          algoDelta: 15,
          trustDelta: -4,
          diversityDelta: -5,
          aiVisibilityBoost: 0.14,
          outcomeText: '전광판 유행에 맞춰 쇼윈도를 싹 바꿨습니다! AI 알림을 본 손님들이 우르르 몰려옵니다.',
        },
        {
          id: 'stay_calm',
          label: '유행은 3일짜리, 평소 페이스 유지',
          description: '안정적인 자금 유지, 소신 있는 매장 이미지 축적',
          algoDelta: -6,
          trustDelta: 8,
          diversityDelta: 4,
          outcomeText: '무리한 사재기 대신 단골들이 좋아하는 균형 잡힌 매대를 지켰습니다.',
        },
      ],
    };
  }

  // 2. Day 4: Three-Day Crash ("훅 시들해진 유행과 재고 폭탄")
  if (state.day === 4 && !seen('evt_three_day_crash')) {
    return {
      id: 'evt_three_day_crash',
      day: state.day,
      category: 'hyper_trend',
      title: '📉 유행 3일 천하: "어제 그거 아직도 팔아요?"',
      body: `며칠 전 줄을 서서 찾던 "${topName}" 키워드가 AI 인기 검색어에서 4계단 내려가자마자, 거짓말처럼 손님들이 "요즘 다들 다른 거 사던데…"라며 발길을 돌립니다. 이 도시의 소비 주기는 갈수록 짧아지고 있습니다.`,
      choices: [
        {
          id: 'flash_clearance',
          label: '과감히 반짝 세일로 털고 다음 유행을 준비한다',
          description: '현금 일부 회수, 빠른 트렌드 전환(AI 동조 상승)',
          cashDelta: Math.round(pack.startingCapital * 0.03),
          algoDelta: 10,
          trustDelta: -3,
          diversityDelta: -3,
          outcomeText: '발 빠르게 재고를 정리하고 다음 추천 키워드를 예의주시하기 시작했습니다.',
        },
        {
          id: 'honest_story',
          label: '"유행이 지나도 좋은 건 좋습니다" — 솔직한 손글씨 안내문 부착',
          description: '합리적·취향형 손님 호감 상승, 단골 신뢰 강화',
          algoDelta: -8,
          trustDelta: 10,
          reputationDelta: 0.12,
          diversityDelta: 5,
          outcomeText: '"사장님 말씀이 맞아요, 유행 지나니까 오히려 여유롭게 고를 수 있어 좋네요!"',
        },
      ],
    };
  }

  // 3. Day 6: Convenience Paradox (AI 악마화 금지 — 현대인의 편리함 의존 조명)
  if (state.day === 6 && !seen('evt_convenience_paradox')) {
    return {
      id: 'evt_convenience_paradox',
      day: state.day,
      category: 'convenience_paradox',
      title: '📱 단골의 솔직한 고백: "편하긴 진짜 편하거든요"',
      body: `자주 오던 직장인 손님이 민망한 듯 웃으며 말합니다. "사장님 ${pack.nameKo}의 ${hiddenName}이 훨씬 좋은 건 아는데, 야근하고 지칠 땐 그냥 AI가 1위로 찍어주는 걸 10초 만에 고르게 되더라고요. 실패할 걱정이 없으니까요."`,
      choices: [
        {
          id: 'empathize_bridge',
          label: '"바쁠 땐 AI 추천도 좋죠! 대신 여유 있을 때 한 번만 비교해 보세요"',
          description: 'AI 편리함을 인정하면서도 체험/큐레이션 신뢰 상승 (균형 철학)',
          algoDelta: 2,
          trustDelta: 12,
          reputationDelta: 0.15,
          diversityDelta: 5,
          outcomeText: '손님이 크게 고개를 끄덕였습니다. "맞아요, 가끔은 직접 고르는 재미도 챙겨야죠!"',
        },
        {
          id: 'push_quick_ai',
          label: '"그래서 저희도 AI 추천 1위 픽 코너를 입구에 따로 뒀어요!"',
          description: '효율·편리함 극대화, AI 동조 성향 상승',
          algoDelta: 14,
          trustDelta: 2,
          aiVisibilityBoost: 0.08,
          diversityDelta: -4,
          outcomeText: '바쁜 손님들이 빠르게 고르고 나가는 회전율이 확실히 높아졌습니다.',
        },
      ],
    };
  }

  // 4. Day 8: AI Summary Misquote ("AI 한 줄 요약의 오해" — 업종별 맞춤 대사!)
  if (state.day === 8 && !seen('evt_ai_summary_glitch')) {
    const glitchQuote =
      pack.engineType === 'kitchen'
        ? '"여기 극강의 매운맛만 판다던데요?"'
        : pack.engineType === 'space'
          ? '"여기 회원권 강매하고 엄청 시끄럽다던데요?"'
          : '"여기 구형 모델·리퍼 제품만 판다던데요?"';
    return {
      id: 'evt_ai_summary_glitch',
      day: state.day,
      category: 'convenience_paradox',
      title: `🤖 AI 요약 오류: ${glitchQuote}`,
      body: `어느 블로그의 농담 반 후기를 AI가 그대로 요약하는 바람에, 오늘 하루 종일 손님들이 "${state.shopName}"에 대해 엉뚱한 소문을 묻고 있습니다. AI 답변 한 줄이 ${pack.nameKo}의 첫인상을 통째로 바꿔놓는 시대입니다.`,
      choices: [
        {
          id: 'playful_counter',
          label: '유쾌하게 받아친다! "AI도 가끔 헛다리 짚어요 — 직접 확인해 보세요" 배너 설치',
          description: '유머와 진정성으로 평판·신뢰 상승, 탐험형 손님 호응',
          cashDelta: -Math.round(pack.startingCapital * 0.015),
          algoDelta: -5,
          trustDelta: 12,
          reputationDelta: 0.18,
          diversityDelta: 4,
          outcomeText: '유쾌한 배너 사진이 동네 커뮤니티에 퍼지며 호기심 가득한 새 손님들이 찾아왔습니다!',
        },
        {
          id: 'seo_cleanup',
          label: '정확한 매장 소개글을 공식 채널과 지도에 꼼꼼히 등록한다',
          description: 'AI 인용 출처 정확도 개선, 균형 잡힌 노출 상승',
          cashDelta: -Math.round(pack.startingCapital * 0.02),
          algoDelta: 6,
          trustDelta: 6,
          aiVisibilityBoost: 0.06,
          outcomeText: '정확한 정보가 반영되며 오해가 깔끔하게 풀렸습니다. 기술도 결국 잘 다뤄야 빛납니다.',
        },
      ],
    };
  }

  // 5. Day 10: Citation Broker Temptation ("출처 도배로 AI 순위 올려드립니다")
  if (state.day === 10 && !seen('evt_citation_broker')) {
    const fee = Math.round(pack.startingCapital * 0.08);
    return {
      id: 'evt_citation_broker',
      day: state.day,
      category: 'broker',
      title: '🕶️ 수상한 마케팅 브로커의 제안',
      body: `정장을 빼입은 브로커가 명함을 내밉니다. "사장님, AI가 인용하는 블로그와 커뮤니티에 '${state.shopName}' 후기 300개를 뿌려드릴까요? 다음 주 추천 순위 바로 띄워드립니다. 비용은 ${fee.toLocaleString()}원입니다."`,
      choices: [
        {
          id: 'accept_broker',
          label: '제안을 수락한다 (단기 AI 노출 급상승)',
          description: '즉시 AI 가시성 급등, 하지만 신뢰도 및 진정성 훼손 리스크',
          cashDelta: -fee,
          algoDelta: 22,
          trustDelta: -18,
          aiVisibilityBoost: 0.22,
          diversityDelta: -8,
          reputationDelta: -0.2,
          outcomeText: '며칠 뒤 AI 답변에 우리 가게 이름이 뜨기 시작했지만, 과장 광고를 눈치챈 단골 몇 명이 씁쓸해합니다.',
        },
        {
          id: 'reject_broker',
          label: '단호히 거절한다 ("진짜 손님 입소문으로 승부할게요")',
          description: '비용 지출 없음, 장기 신뢰와 평판 상승',
          algoDelta: -10,
          trustDelta: 14,
          reputationDelta: 0.18,
          diversityDelta: 6,
          outcomeText: '브로커는 어깨를 으쓱하며 돌아갔지만, 옆에서 대화를 들은 손님이 엄지를 치켜세웠습니다.',
        },
      ],
    };
  }

  // 6. Day 12: Franchise HQ Manual vs Independent Local Artisan Visit
  if (state.day === 12 && !seen('evt_midgame_dilemma')) {
    if (state.startupType === 'franchise') {
      return {
        id: 'evt_midgame_dilemma',
        day: state.day,
        category: 'franchise_hq',
        title: '🏢 프랜차이즈 본사의 긴급 알고리즘 지침',
        body: `본사에서 공문이 내려왔습니다. "이번 주 GenRank 순위 방어를 위해 전 가맹점 쇼윈도에 마진이 거의 없는 미끼 인기 상품만 전면 배치하십시오." 본사 덕에 손님은 많지만 자율성이 점점 줄어듭니다.`,
        choices: [
          {
            id: 'obey_hq',
            label: '본사 지침을 100% 따른다',
            description: '본사 지원금 수령 & AI 노출 강화, 단 독자적 신뢰는 하락',
            cashDelta: Math.round(pack.startingCapital * 0.05),
            algoDelta: 18,
            trustDelta: -10,
            aiVisibilityBoost: 0.1,
            diversityDelta: -6,
            outcomeText: '본사 우수 가맹점 표창을 받았지만, 옆 동네 지점과 완벽히 똑같은 매장이 되었습니다.',
          },
          {
            id: 'negotiate_autonomy',
            label: '단골 취향 코너 1칸만큼은 지키겠다고 협의한다',
            description: '약간의 페널티를 감수하고 매장 개성과 단골 신뢰 확보',
            cashDelta: -Math.round(pack.startingCapital * 0.02),
            algoDelta: -8,
            trustDelta: 14,
            reputationDelta: 0.15,
            diversityDelta: 6,
            outcomeText: '본사 담당자가 난색을 표했지만, 단골들은 "여긴 다른 지점이랑 다르다"며 더 자주 찾아옵니다.',
          },
        ],
      };
    }

    const artisanMaker =
      pack.engineType === 'kitchen'
        ? '작은 농장·양조장 제작자'
        : pack.engineType === 'space'
          ? '독립 웰니스·장비 강사/제작자'
          : '작은 독립 브랜드·공방 제작자';

    return {
      id: 'evt_midgame_dilemma',
      day: state.day,
      category: 'local_artisan',
      title: '🌿 AI 검색 결과 0건, 무명 장인의 협업 요청',
      body: `${artisanMaker}가 찾아왔습니다. "검색해도, AI한테 물어봐도 저희 이름은 한 줄도 안 떠요. 그래도 품질 하나는 자신 있는데… 사장님 ${pack.nameKo} 한쪽에라도 소개해 주실 수 있을까요?"`,
      choices: [
        {
          id: 'partner_artisan',
          label: '기꺼이 메인 코너를 내어준다',
          description: '초기 정착비 소폭 소요, 단골 신뢰·도시 다양성 크게 상승',
          cashDelta: -Math.round(pack.startingCapital * 0.03),
          algoDelta: -14,
          trustDelta: 18,
          reputationDelta: 0.22,
          diversityDelta: 10,
          outcomeText: 'AI는 모르는 숨은 보석을 알아본 탐험형 손님들이 열광하며 SNS에 후기를 올리기 시작했습니다!',
        },
        {
          id: 'decline_politely',
          label: '아쉽지만 지금은 회전율 높은 상품에 집중한다',
          description: '현금 흐름 방어, 실리적 운영',
          algoDelta: 8,
          trustDelta: -4,
          diversityDelta: -3,
          outcomeText: '현실적인 경영 판단으로 자금을 지켰습니다. 대신 골목의 작은 공방 하나가 더 조용해졌습니다.',
        },
      ],
    };
  }

  // 7. Day 15: Neighboring Shop Closing ("옆 가게 셔터가 내려갔다")
  if (state.day === 15 && !seen('evt_neighbor_shutter')) {
    return {
      id: 'evt_neighbor_shutter',
      day: state.day,
      category: 'local_artisan',
      title: '🚪 이웃 가게의 셔터와 새로운 체인 간판',
      body: `15년 동안 골목을 지키던 옆집 작은 가게가 결국 셔터를 내렸습니다. "우린 인터넷에 글 올릴 줄도 모르고, AI가 한 번도 추천을 안 해줘서…" 그 자리엔 대형 AI 체인점이 들어온다는 현수막이 걸렸습니다.`,
      choices: [
        {
          id: 'alley_map_collab',
          label: '남은 골목 상인들과 "동네 직접 발견 지도"를 함께 제작한다',
          description: '소액 제작비 지출, 도시 다양성·단골 애정 크게 상승',
          cashDelta: -Math.round(pack.startingCapital * 0.035),
          algoDelta: -10,
          trustDelta: 16,
          reputationDelta: 0.2,
          diversityDelta: 12,
          outcomeText: '종이 지도를 들고 골목을 탐험하는 손님들이 늘어나며 거리에 다시 온기가 돌기 시작했습니다.',
        },
        {
          id: 'focus_own_edge',
          label: '새 체인점 유동인구를 흡수할 수 있게 쇼윈도 경쟁력을 강화한다',
          description: '실리적 집객 강화, 경쟁 상권 적응',
          algoDelta: 10,
          trustDelta: 2,
          aiVisibilityBoost: 0.07,
          diversityDelta: -4,
          outcomeText: '대형 체인점 옆에서도 밀리지 않는 영리한 상권 전략으로 매출을 방어했습니다.',
        },
      ],
    };
  }

  // 8. Day 17: Viral Short-Form Creator Offer (업종별 맞춤!)
  if (state.day === 17 && !seen('evt_creator_collab')) {
    const stuntPitch =
      pack.engineType === 'kitchen'
        ? `'${topName}'에 자극적인 특제 토핑을 산더미처럼 얹어 15초 먹방 숏폼을 찍으면`
        : pack.engineType === 'space'
          ? `매장에서 자극적인 '24시간 극한 챌린지' 15초 숏폼을 찍으면`
          : `'${topName}'으로 과장된 극한 비교·언박싱 15초 숏폼을 찍으면`;
    return {
      id: 'evt_creator_collab',
      day: state.day,
      category: 'hyper_trend',
      title: '🎬 숏폼 크리에이터의 번개 협업 제안',
      body: `구독자 40만 명을 보유한 크리에이터가 찾아왔습니다. "사장님, ${stuntPitch} 내일부터 바로 AI 추천 1위 떡상합니다! 대신 자극적인 연출 좀 들어갈게요."`,
      choices: [
        {
          id: 'viral_stunt',
          label: '자극적이더라도 일단 화제성부터 잡는다!',
          description: '즉시 큰 보너스 매출 + AI 노출 급등, 단 과장 기대감 리스크',
          cashDelta: Math.round(pack.startingCapital * 0.08),
          algoDelta: 18,
          trustDelta: -10,
          aiVisibilityBoost: 0.16,
          diversityDelta: -5,
          outcomeText: '영상이 하룻밤 만에 100만 조회수를 돌파했습니다! 가게 앞이 인증샷 줄로 가득 찼습니다.',
        },
        {
          id: 'authentic_review',
          label: '"과장 없이 평소 모습 그대로, 진짜 강점만 담아주세요"',
          description: '화제성은 적당하지만 장기 신뢰와 평판이 단단히 상승',
          cashDelta: Math.round(pack.startingCapital * 0.03),
          algoDelta: -2,
          trustDelta: 14,
          reputationDelta: 0.2,
          diversityDelta: 6,
          outcomeText: '"광고 같지 않고 진심이 느껴진다"는 댓글이 달리며 질 좋은 신규 손님이 찾아옵니다.',
        },
      ],
    };
  }

  // 9. Day 20: Major AI Algorithm Patch v8.0 ("AI 추천 알고리즘 대격변")
  if (state.day === 20 && !seen('evt_algo_patch_v8')) {
    return {
      id: 'evt_algo_patch_v8',
      day: state.day,
      category: 'hyper_trend',
      title: '🔄 긴급 공지: 도시 AI 추천 엔진 v8.0 대규모 패치',
      body: `주요 AI 서비스들이 일제히 추천 가중치를 개편했습니다! 어제까지 부동의 1위였던 브랜드들이 흔들리고, 그동안 주목받지 못했던 중위권·로컬 출처들이 새롭게 노출되기 시작했습니다.`,
      choices: [
        {
          id: 'rebalance_mix',
          label: '실제 GenRank 변동을 분석해 인기 상품과 숨은 상품을 재편한다',
          description: '데이터 기반 유연한 대응 — 자금 보너스 및 평판 상승',
          cashDelta: Math.round(pack.startingCapital * 0.05),
          algoDelta: 4,
          trustDelta: 8,
          reputationDelta: 0.15,
          diversityDelta: 5,
          outcomeText: '데이터의 변화를 맹신하지 않고 영리하게 해석해 상권 변화에 가장 먼저 적응했습니다!',
        },
        {
          id: 'double_down_regulars',
          label: '"알고리즘이 몇 번 바뀌든 우리 단골은 안 바뀝니다" — 단골 감사제 개최',
          description: '소액 이벤트비 지출, 단골 애정과 도시 다양성 극대화',
          cashDelta: -Math.round(pack.startingCapital * 0.03),
          algoDelta: -12,
          trustDelta: 20,
          reputationDelta: 0.22,
          diversityDelta: 9,
          outcomeText: '알고리즘 대격변 속에서도 가게 안은 단골들의 웃음소리로 흔들림이 없었습니다.',
        },
      ],
    };
  }

  // 10. Day 22+: Late AI Irony ("뒤늦게 AI 추천 1위에 오른 내 개인 가게의 역설!")
  if (
    state.day >= 22 &&
    regularCount >= 5 &&
    state.belovedMeter >= 48 &&
    !seen('evt_late_ai_irony')
  ) {
    return {
      id: 'evt_late_ai_irony',
      day: state.day,
      category: 'late_ai_irony',
      title: '🌊 뒤늦은 추천의 역설: "이제 AI도 여길 추천하네요!"',
      body: `단골들의 진심 어린 입소문이 쌓이자, 마침내 주요 AI들이 "${state.shopName}"을 추천 목록에 올리기 시작했습니다! 갑자기 줄이 길어지며 매출이 뛰었지만, 오래된 단골 민수님이 자리 없는 가게를 보며 발길을 돌립니다.`,
      choices: [
        {
          id: 'protect_regulars',
          label: '단골 우선 예약/전용 코너를 마련해 기존 손님을 지킨다',
          description: '단기 매출 일부 양보, 최고의 단골 신뢰 & 전설적 평판 확보',
          algoDelta: -6,
          trustDelta: 20,
          reputationDelta: 0.25,
          diversityDelta: 8,
          outcomeText: '"인기 많아져도 안 변했네요!" 단골들이 감동하며 오히려 더 뜨거운 입소문을 퍼뜨립니다.',
        },
        {
          id: 'scale_for_crowd',
          label: '몰려온 AI 유입 손님을 최대로 받기 위해 회전율을 극대화한다',
          description: '즉시 큰 수익 + AI 가시성 급등, 단 일부 단골 아쉬움',
          cashDelta: Math.round(pack.startingCapital * 0.1),
          algoDelta: 16,
          trustDelta: -8,
          aiVisibilityBoost: 0.18,
          outcomeText: '역대 최고 일매출을 기록했습니다! 이제 도시의 모두가 이 가게 이름을 압니다.',
        },
      ],
    };
  }

  // 11. Day 25: Urban Diversity Festival ("도시 취향 발견 페스티벌")
  if (state.day === 25 && !seen('evt_diversity_festival')) {
    return {
      id: 'evt_diversity_festival',
      day: state.day,
      category: 'local_artisan',
      title: '🎪 주말 특별전: "AI 없이 고르는 하루" 골목 축제',
      body: `시민 단체가 하루 동안 스마트폰 추천을 끄고 직접 발길 닿는 가게에 들어가는 골목 축제를 열었습니다. 거리가 모처럼 천천히 걷는 사람들로 활기를 띱니다.`,
      choices: [
        {
          id: 'join_tasting_booth',
          label:
            pack.engineType === 'kitchen'
              ? '시식 부스를 열어 숨은 시그니처 맛을 직접 보여준다'
              : '직접 체험·시연 부스를 열어 숨은 시그니처 매력을 보여준다',
          description: '축제 수익 + 단골 신뢰 및 도시 다양성 대폭 상승',
          cashDelta: Math.round(pack.startingCapital * 0.06),
          algoDelta: -8,
          trustDelta: 15,
          reputationDelta: 0.2,
          diversityDelta: 10,
          outcomeText: '"AI 없이 골랐는데 오늘이 제일 재밌었어요!" 수많은 시민들이 우리 가게를 기억했습니다.',
        },
        {
          id: 'compare_booth',
          label: '"AI 1위 vs 사장님 추천 블라인드 테스트" 이벤트를 연다',
          description: '재치 있는 기획으로 큰 수익과 균형 철학 호평 획득',
          cashDelta: Math.round(pack.startingCapital * 0.09),
          algoDelta: 4,
          trustDelta: 12,
          reputationDelta: 0.22,
          diversityDelta: 6,
          outcomeText: '블라인드 테스트가 대박이 났습니다! AI 추천의 장점과 숨은 보석의 매력을 모두 즐겼습니다.',
        },
      ],
    };
  }

  // 12. Day 34+ (Endless mode): Media Documentary Interview
  if (state.day === 34 && !seen('evt_endless_docu')) {
    return {
      id: 'evt_endless_docu',
      day: state.day,
      category: 'convenience_paradox',
      title: '📺 다큐멘터리 인터뷰: "추천사회에서 살아남은 가게"',
      body: `1분기를 넘겨 도시의 명물이 된 "${state.shopName}"에 방송국 취재팀이 찾아왔습니다. 카메라 앞에서 진행자가 묻습니다. "사장님에게 AI 추천이란 어떤 의미인가요?"`,
      choices: [
        {
          id: 'answer_tool',
          label: '"훌륭한 나침반이지만, 목적지까지 대신 걸어주진 않죠."',
          description: '명언으로 화제! 평판·신뢰·다양성 모두 상승',
          cashDelta: Math.round(pack.startingCapital * 0.07),
          trustDelta: 14,
          reputationDelta: 0.2,
          diversityDelta: 8,
          outcomeText: '방송 이후 전국에서 찾아오는 손님들로 가게의 새 챕터가 열렸습니다!',
        },
        {
          id: 'answer_wave',
          label: '"거대한 파도입니다. 잘 읽고 서핑하면 최고의 기회가 되죠."',
          description: '트렌드 감각 극찬! 수익과 AI 가시성 대폭 상승',
          cashDelta: Math.round(pack.startingCapital * 0.11),
          algoDelta: 12,
          aiVisibilityBoost: 0.12,
          outcomeText: '창업가들의 롤모델로 소개되며 2호점·프랜차이즈 문의가 쇄도합니다!',
        },
      ],
    };
  }

  return null;
}

/**
 * Evaluates multi-ending (4 main + 1 hidden/bankruptcy) at settlement day or bankruptcy.
 */
export function evaluateEnding(state: GameState, isBankrupt = false): EndingResult {
  const regularCount = state.citizens.filter((c) => c.isRegular).length;
  let id: EndingId = 'coexistence_curator';

  if (isBankrupt || (state.cash < 0 && state.reputation < 2.2)) {
    id = 'vanished_shop';
  } else if (
    state.startupType === 'independent' &&
    state.belovedMeter >= 65 &&
    state.aiVisibilityMeter >= 48 &&
    regularCount >= 9
  ) {
    id = 'made_the_ranking';
  } else if (state.algoAlignment >= 20 && state.aiVisibilityMeter >= 55) {
    id = 'algorithm_crown';
  } else if (state.belovedMeter >= 55 && state.trustOrientation >= 16) {
    id = 'unmapped_beloved';
  } else if (state.cash >= 0 && state.reputation >= 3.1) {
    id = 'coexistence_curator';
  } else {
    id = 'vanished_shop';
  }

  const copyMap: Record<EndingId, { titleKo: string; subtitleKo: string; epilogueKo: string }> = {
    algorithm_crown: {
      titleKo: '엔딩 A. 《알고리즘의 왕관》',
      subtitleKo: '유행의 파도를 완벽하게 탄 트렌드 지배자',
      epilogueKo:
        '당신의 가게는 AI 추천 순위표의 완벽한 승자가 되었습니다. 거리는 효율적이고 실패 없는 소비로 빛나지만, 쇼윈도는 옆 가게와 점점 닮아가고 있습니다. 오늘 밤도 당신은 내일 갱신될 AI 추천 순위표를 새로고침합니다.',
    },
    unmapped_beloved: {
      titleKo: '엔딩 B. 《지도에 없는 단골집》',
      subtitleKo: 'AI는 몰라도 사람은 기억하는 골목의 등대',
      epilogueKo:
        'AI에게 물어보면 여전히 다른 대기업 브랜드가 먼저 나옵니다. 그럼에도 비 오는 날 저녁, 사람들은 휴대폰을 주머니에 넣고 자연스럽게 당신의 가게 문을 엽니다. 추천받지 못해도, 사랑받는 가게는 사라지지 않습니다.',
    },
    coexistence_curator: {
      titleKo: '엔딩 C. 《공존의 편집자》',
      subtitleKo: 'AI의 편리함과 사람의 안목을 잇는 번역가',
      epilogueKo:
        'AI 추천 1위를 보고 처음 들어온 손님이, 당신의 한마디 큐레이션을 통해 평생의 취향을 발견하고 나갑니다. 효율과 다양성이 대립하지 않고 공존할 수 있음을, 당신의 작은 가게가 이 도시에 증명해 보였습니다.',
    },
    made_the_ranking: {
      titleKo: '히든 엔딩 E. 《추천을 만든 가게》',
      subtitleKo: '사람의 사랑이 마침내 알고리즘을 움직이다',
      epilogueKo:
        '추천 0점으로 시작해 오직 품질과 진심, 신메뉴와 입소문으로 버텨낸 당신의 브랜드가 마침내 도시의 AI 추천 목록을 뒤집었습니다. 알고리즘이 유행을 만든 게 아니라, 사람들의 사랑이 알고리즘을 가르친 순간입니다.',
    },
    vanished_shop: {
      titleKo: '엔딩 D. 《존재하지 않는 가게》',
      subtitleKo: '추천의 파도에도, 기억의 골목에도 닿지 못한 간판',
      epilogueKo:
        '빠르게 떴다가 훅 식어버리는 유행 속에서 자금과 신뢰를 모두 지키기란 쉽지 않았습니다. 불 꺼진 쇼윈도 너머로 시민들은 오늘도 스마트 글래스가 안내하는 다음 1위 매장을 향해 발걸음을 옮깁니다.',
    },
  };

  const meta = copyMap[id];
  return {
    id,
    ...meta,
    dayReached: state.day,
    finalCash: state.cash,
    finalReputation: Number(state.reputation.toFixed(2)),
    regularCount,
    aiVisibilityMeter: state.aiVisibilityMeter,
    belovedMeter: state.belovedMeter,
    cityDiversityIndex: state.cityDiversityIndex,
    canContinueEndless: !isBankrupt,
  };
}

/**
 * Generates a Quarterly City Chronicle for endless Kairosoft-style progression.
 */
export function buildQuarterlyChronicle(state: GameState): QuarterlyChronicle {
  const quarter = Math.floor(state.day / 28);
  const headline =
    state.cityDiversityIndex >= 65
      ? `[제${quarter}분기 도시 백서] 골목의 반란: 개인 취향과 숨은 로컬 상권의 부활`
      : state.cityDiversityIndex <= 35
        ? `[제${quarter}분기 도시 백서] 완벽한 효율의 거리: 상권의 70%가 AI 추천 1위 체인으로 통합`
        : `[제${quarter}분기 도시 백서] 알고리즘과 단골 사이: 균형을 찾아가는 추천사회`;

  const summary = `영업 ${state.day}일차 기준, "${state.shopName}"의 AI 가시성은 ${state.aiVisibilityMeter}점, 단골 애정도는 ${state.belovedMeter}점, 도시 다양성 지수는 ${state.cityDiversityIndex}점을 기록했습니다.`;

  return {
    quarter,
    day: state.day,
    headline,
    summary,
    cityDiversityIndex: state.cityDiversityIndex,
    aiVisibilityMeter: state.aiVisibilityMeter,
    belovedMeter: state.belovedMeter,
  };
}
