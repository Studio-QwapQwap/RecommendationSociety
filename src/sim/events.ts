import type {
  EndingId,
  EndingResult,
  GameState,
  QuarterlyChronicle,
  SectorPack,
  SocialEvent,
} from './types.ts';

/**
 * Generates sector-templated social satire events that automatically adapt
 * to ANY of the 29 sectors while highlighting extreme AI-recommendation dependency
 * (without painting AI itself as evil!).
 */
export function maybeTriggerSocialEvent(state: GameState, pack: SectorPack): SocialEvent | null {
  if (state.pendingEvent) return state.pendingEvent;

  const topAiItem = [...state.items].sort((a, b) => b.aiVisibility - a.aiVisibility)[0];
  const hiddenItem = [...state.items].sort((a, b) => a.aiVisibility - b.aiVisibility)[0];
  const topName = topAiItem?.nameKo ?? '인기 1위 상품';
  const hiddenName = hiddenItem?.nameKo ?? '숨은 로컬 상품';
  const regularCount = state.citizens.filter((c) => c.isRegular).length;

  // 1. Day 3: Hyper-Trend Viral Surge ("빠바바바박 떴다가 훅 식는" 사회의 첫 체감!)
  if (state.day === 3 && !state.triggeredEventIds.includes('evt_hyper_boom')) {
    return {
      id: 'evt_hyper_boom',
      day: state.day,
      category: 'hyper_trend',
      title: `⚡ [속보] "${topName}", AI 추천 1위 싹쓸이!`,
      body: `어젯밤 주요 AI 6곳의 답변에 "${topName}"이 나란히 1위로 등장했습니다. 아침부터 거리 전광판이 시안색으로 점멸하며 ${pack.nameKo} 앞이 술렁입니다. 다만 이 도시의 유행은 빠바바바박 떴다가 며칠 만에 훅 식기로 악명 높습니다.`,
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

  // 2. Day 6: Convenience Paradox (AI를 악마화하지 않고 '편리함 의존'의 양면을 조명)
  if (state.day === 6 && !state.triggeredEventIds.includes('evt_convenience_paradox')) {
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

  // 3. Day 9: Citation Broker Temptation ("출처 도배로 AI 순위 올려드립니다")
  if (state.day === 9 && !state.triggeredEventIds.includes('evt_citation_broker')) {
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

  // 4. Day 12: Franchise HQ Manual vs Independent Local Artisan Visit
  if (state.day === 12 && !state.triggeredEventIds.includes('evt_midgame_dilemma')) {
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

    return {
      id: 'evt_midgame_dilemma',
      day: state.day,
      category: 'local_artisan',
      title: '🌿 AI 검색 결과 0건, 무명 장인의 납품 요청',
      body: `작은 공방/농장을 운영하는 로컬 제작자가 찾아왔습니다. "검색해도, AI한테 물어봐도 저희 이름은 한 줄도 안 떠요. 그래도 품질 하나는 자신 있는데… 사장님 가게 한쪽에라도 놓아주실 수 있을까요?"`,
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

  // 5. Day 18+: Late AI Irony ("뒤늦게 AI 추천 1위에 오른 내 개인 가게의 역설!")
  if (
    state.day >= 18 &&
    regularCount >= 6 &&
    state.belovedMeter >= 55 &&
    !state.triggeredEventIds.includes('evt_late_ai_irony')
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
    state.belovedMeter >= 68 &&
    state.aiVisibilityMeter >= 52 &&
    regularCount >= 10
  ) {
    id = 'made_the_ranking';
  } else if (state.algoAlignment >= 20 && state.aiVisibilityMeter >= 58) {
    id = 'algorithm_crown';
  } else if (state.belovedMeter >= 58 && state.trustOrientation >= 18) {
    id = 'unmapped_beloved';
  } else if (state.cash >= 0 && state.reputation >= 3.2) {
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
