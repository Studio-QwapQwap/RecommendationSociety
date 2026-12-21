import type {
  AiSurfaceId,
  Citizen,
  NpcArchetype,
  RivalShopState,
  ShopItemState,
  TasteTag,
  WeatherType,
} from './types.ts';
import type { SeededRng } from './prng.ts';
import { AI_SURFACE_IDS, GENRANK_KO_SURFACES } from './genrank.ts';

const CITIZEN_FIRST_NAMES = [
  '민수', '지현', '서준', '하윤', '도윤', '수빈', '예진', '현우',
  '소연', '태현', '유진', '지훈', '채원', '시우', '나연', '준혁',
  '가은', '우진', '다인', '승민', '은서', '건우', '세아', '동현',
  '지민', '재원', '보라', '성훈', '혜진', '영호', '아름', '정우',
  '수아', '민재', '윤서', '시현', '주원', '서영', '태양', '하린',
  '경민', '지안', '선우', '소율', '연우', '진호', '미라', '찬영',
];

const ALL_TASTE_TAGS: TasteTag[] = [
  'savory', 'spicy', 'sweet', 'healthy', 'crispy', 'craft',
  'budget', 'premium', 'minimal', 'gaming', 'creator', 'cozy', 'trendy', 'eco',
];

interface ArchetypeProfile {
  share: number;
  aiDependency: [number, number];
  priceSensitivity: [number, number];
  tasteWeight: [number, number];
  socialWeight: [number, number];
  trustWeight: [number, number];
  budgetMultiplier: [number, number];
}

const ARCHETYPE_PROFILES: Record<NpcArchetype, ArchetypeProfile> = {
  ai_devotee: {
    share: 0.25,
    aiDependency: [0.50, 0.65],
    priceSensitivity: [0.08, 0.14],
    tasteWeight: [0.08, 0.14],
    socialWeight: [0.12, 0.18],
    trustWeight: [0.08, 0.12],
    budgetMultiplier: [0.95, 1.35],
  },
  rational: {
    share: 0.20,
    aiDependency: [0.12, 0.20],
    priceSensitivity: [0.30, 0.40],
    tasteWeight: [0.26, 0.34],
    socialWeight: [0.04, 0.08],
    trustWeight: [0.12, 0.18],
    budgetMultiplier: [0.90, 1.40],
  },
  taste_driven: {
    share: 0.17,
    aiDependency: [0.02, 0.10],
    priceSensitivity: [0.12, 0.18],
    tasteWeight: [0.48, 0.60],
    socialWeight: [0.04, 0.08],
    trustWeight: [0.16, 0.24],
    budgetMultiplier: [1.05, 1.60],
  },
  trend_chaser: {
    share: 0.16,
    aiDependency: [0.22, 0.32],
    priceSensitivity: [0.08, 0.14],
    tasteWeight: [0.08, 0.14],
    socialWeight: [0.40, 0.50],
    trustWeight: [0.08, 0.12],
    budgetMultiplier: [1.00, 1.45],
  },
  regular: {
    share: 0.12,
    aiDependency: [0.08, 0.14],
    priceSensitivity: [0.12, 0.18],
    tasteWeight: [0.18, 0.24],
    socialWeight: [0.08, 0.12],
    trustWeight: [0.40, 0.50],
    budgetMultiplier: [0.95, 1.35],
  },
  explorer: {
    share: 0.10,
    aiDependency: [-0.20, -0.10], // Negative AI weight: bored by overcrowded #1 hype!
    priceSensitivity: [0.12, 0.18],
    tasteWeight: [0.30, 0.40],
    socialWeight: [0.16, 0.24],
    trustWeight: [0.14, 0.20],
    budgetMultiplier: [1.00, 1.55],
  },
};

function pickWeightedAiSurface(rng: SeededRng): AiSurfaceId {
  const roll = rng.next();
  let acc = 0;
  for (const s of AI_SURFACE_IDS) {
    acc += GENRANK_KO_SURFACES[s].weight;
    if (roll <= acc) return s;
  }
  return 'chatgpt';
}

export function createInitialCitizens(
  count: number,
  sectorBasePrice: number,
  sectorTags: TasteTag[],
  rng: SeededRng,
): Citizen[] {
  const archetypes = Object.keys(ARCHETYPE_PROFILES) as NpcArchetype[];
  const citizens: Citizen[] = [];
  const tagPool = sectorTags.length >= 4 ? sectorTags : ALL_TASTE_TAGS;

  for (let i = 0; i < count; i++) {
    // Stratified allocation by archetype share
    const frac = i / count;
    let acc = 0;
    let archetype: NpcArchetype = 'ai_devotee';
    for (const a of archetypes) {
      acc += ARCHETYPE_PROFILES[a].share;
      if (frac < acc) {
        archetype = a;
        break;
      }
    }

    const p = ARCHETYPE_PROFILES[archetype];
    const t1 = rng.pick(tagPool);
    let t2 = rng.pick(tagPool);
    if (t2 === t1) t2 = rng.pick(ALL_TASTE_TAGS.filter((t) => t !== t1));

    citizens.push({
      id: `cit-${i + 1}`,
      name: CITIZEN_FIRST_NAMES[i % CITIZEN_FIRST_NAMES.length],
      archetype,
      preferredAi: pickWeightedAiSurface(rng),
      aiDependency: rng.range(p.aiDependency[0], p.aiDependency[1]),
      priceSensitivity: rng.range(p.priceSensitivity[0], p.priceSensitivity[1]),
      tasteWeight: rng.range(p.tasteWeight[0], p.tasteWeight[1]),
      socialWeight: rng.range(p.socialWeight[0], p.socialWeight[1]),
      trustWeight: rng.range(p.trustWeight[0], p.trustWeight[1]),
      budget: Math.round(sectorBasePrice * rng.range(p.budgetMultiplier[0], p.budgetMultiplier[1]) * 1.4),
      tasteTags: [t1, t2],
      shopTrust: archetype === 'regular' ? 0.22 : rng.range(-0.02, 0.08),
      visits: 0,
      isRegular: false,
      activeMembershipDays: 0,
      memories: [],
    });
  }

  return citizens;
}

function sigmoid(x: number): number {
  return 1 / (1 + Math.exp(-x));
}

export function computeTasteMatch(citizen: Citizen, item: ShopItemState): number {
  let hits = 0;
  if (item.tasteTags.includes(citizen.tasteTags[0])) hits++;
  if (item.tasteTags.includes(citizen.tasteTags[1])) hits++;
  return hits === 2 ? 1.0 : hits === 1 ? 0.55 : 0.1;
}

export interface EntryDecision {
  entered: boolean;
  ignoredDueToZeroAi: boolean;
}

/**
 * Step 1: Does a passing citizen enter the shop?
 * Visually drives "AI cyan arrows" vs "warm regular footsteps" and "ignored transparent shop".
 */
export function evaluateShopEntry(
  citizen: Citizen,
  displayedItems: ShopItemState[],
  shopAiVisibilityBonus: number,
  localBuzz: number,
  weather: WeatherType,
  comfortBonus: number,
  rng: SeededRng,
): EntryDecision {
  if (displayedItems.length === 0) {
    return { entered: false, ignoredDueToZeroAi: false };
  }

  const windowItems = displayedItems.filter((i) => i.shelfSlot === 'window');
  const focusItems = windowItems.length > 0 ? windowItems : displayedItems.slice(0, 2);

  let bestWindowAttraction = 0;
  let maxAiSeen = shopAiVisibilityBonus;

  for (const item of focusItems) {
    const perceivedAi = Math.min(1, (item.surfaceBias[citizen.preferredAi] ?? item.aiVisibility) + shopAiVisibilityBonus);
    maxAiSeen = Math.max(maxAiSeen, perceivedAi);
    const taste = computeTasteMatch(citizen, item);
    const curationSignal = item.shelfSlot === 'curation' ? 0.28 : 0;

    let attr = 0;
    if (citizen.archetype === 'explorer') {
      // Explorers are drawn to low-AI hidden gems and signature recipes
      attr = (1 - perceivedAi) * 0.6 + taste * 0.4 + (item.isSignatureRecipe ? 0.25 : 0);
    } else {
      attr =
        Math.max(0, citizen.aiDependency) * perceivedAi * 1.15 +
        citizen.tasteWeight * taste +
        citizen.socialWeight * Math.max(0, item.wordOfMouth + item.trendMomentum * 0.5) +
        curationSignal;
    }
    bestWindowAttraction = Math.max(bestWindowAttraction, attr);
  }

  const weatherMod =
    weather === 'rainy'
      ? citizen.isRegular
        ? 0.25
        : -0.35
      : weather === 'hype_storm'
        ? citizen.archetype === 'ai_devotee' || citizen.archetype === 'trend_chaser'
          ? 0.45
          : -0.05
        : 0;

  const logit =
    -0.95 +
    bestWindowAttraction * 1.85 +
    citizen.shopTrust * 1.8 +
    (citizen.isRegular ? 0.72 : 0) +
    localBuzz * 0.95 +
    comfortBonus * 0.5 +
    weatherMod;

  const entered = rng.chance(sigmoid(logit));

  // Track the iconic 《추천사회》 moment: AI devotees walking past an invisible independent shop
  const ignoredDueToZeroAi =
    !entered &&
    maxAiSeen < 0.18 &&
    (citizen.archetype === 'ai_devotee' || citizen.archetype === 'trend_chaser');

  return { entered, ignoredDueToZeroAi };
}

export interface PurchaseDecision {
  boughtItem: ShopItemState | null;
  utility: number;
  wasAiDriven: boolean;
  leaveReason?: string;
}

/**
 * Step 2: Inside the shop, citizen evaluates displayed items within budget.
 */
export function evaluatePurchase(
  citizen: Citizen,
  displayedItems: ShopItemState[],
  rival: RivalShopState,
  shopAiVisibilityBonus: number,
  demoBoost: number,
  curatedItemId: string | null,
  rng: SeededRng,
): PurchaseDecision {
  const available = displayedItems.filter((i) => i.stock > 0 && i.playerPrice <= citizen.budget);
  if (available.length === 0) {
    return {
      boughtItem: null,
      utility: 0,
      wasAiDriven: false,
      leaveReason: '예산에 맞는 재고가 없네...',
    };
  }

  let bestItem: ShopItemState | null = null;
  let bestUtility = -999;
  let bestAiTerm = 0;

  for (const item of available) {
    const perceivedAi = Math.min(1, (item.surfaceBias[citizen.preferredAi] ?? item.aiVisibility) + shopAiVisibilityBonus);
    const taste = computeTasteMatch(citizen, item);

    // Price attractiveness relative to recommended price
    const priceRatio = item.playerPrice / Math.max(1, item.recommendedPrice);
    const priceValue = Math.max(-0.9, Math.min(0.6, 1.08 - priceRatio));

    // Rival crowding penalty: if rival stocks same popular item cheaper, buyers defect!
    let crowdingPenalty = 0;
    if (rival.carriedItemIds.includes(item.id)) {
      const rivalPrice = item.recommendedPrice * (rival.priceRatioByItemId[item.id] ?? 0.98);
      if (item.playerPrice > rivalPrice) {
        crowdingPenalty = Math.min(0.65, ((item.playerPrice - rivalPrice) / rivalPrice) * 1.4);
      }
    }

    // Buzz = local word-of-mouth + active hyper-trend wave
    const hypeBoost =
      item.hypePhase === 'booming'
        ? 0.42
        : item.hypePhase === 'peaked'
          ? 0.22
          : item.hypePhase === 'crashing'
            ? -0.38
            : 0;
    const socialSignal = Math.max(-0.4, Math.min(1.2, item.wordOfMouth * 0.9 + item.trendMomentum * 0.45 + hypeBoost));

    // Curation & demo zone let hidden gems shine without AI rank; negative demoBoost models poor space cleanliness!
    const isCurated = curatedItemId === item.id || item.shelfSlot === 'curation';
    const trustFactor = Math.max(0.15, 0.45 + citizen.shopTrust);
    const spaceCleanlinessPenalty = demoBoost < 0 ? demoBoost : 0;
    const curationBoost =
      (isCurated ? 0.36 * trustFactor : 0) +
      (demoBoost > 0 && (item.position === 'hidden_local' || item.isSignatureRecipe)
        ? demoBoost * item.trueQuality * 0.45
        : 0) +
      spaceCleanlinessPenalty;

    // Past memory of same item or sub-category
    let memoryBonus = 0;
    const recentMemories = citizen.memories.slice(-4);
    for (const mem of recentMemories) {
      if (mem.itemId === item.id) {
        memoryBonus += mem.satisfaction >= 0.68 ? 0.24 : mem.satisfaction <= 0.4 ? -0.38 : 0;
      } else if (mem.subCategoryId === item.subCategoryId) {
        memoryBonus += mem.satisfaction >= 0.72 ? 0.1 : mem.satisfaction <= 0.35 ? -0.14 : 0;
      }
    }

    const aiTerm =
      citizen.archetype === 'explorer'
        ? citizen.aiDependency * perceivedAi + (item.position === 'hidden_local' ? 0.28 : 0)
        : citizen.aiDependency * perceivedAi;

    const qualityHint =
      (item.inspected || demoBoost > 0.15 ? item.trueQuality : 0.55) * 0.22;

    const utility =
      aiTerm +
      citizen.tasteWeight * taste +
      citizen.priceSensitivity * (priceValue + qualityHint) +
      citizen.socialWeight * socialSignal +
      citizen.trustWeight * (0.3 + citizen.shopTrust * 0.65) +
      curationBoost +
      memoryBonus -
      crowdingPenalty +
      rng.range(-0.07, 0.07);

    if (utility > bestUtility) {
      bestUtility = utility;
      bestItem = item;
      bestAiTerm = aiTerm;
    }
  }

  const buyThreshold = 0.44;
  if (!bestItem || bestUtility < buyThreshold) {
    const leaveReason =
      bestItem && bestItem.playerPrice > bestItem.recommendedPrice * 1.15
        ? '옆 가게보다 좀 비싼 것 같은데...'
        : 'AI가 추천해 준 게 딱히 안 보이네.';
    return { boughtItem: null, utility: bestUtility, wasAiDriven: false, leaveReason };
  }

  return {
    boughtItem: bestItem,
    utility: bestUtility,
    wasAiDriven: bestAiTerm > 0.22 && bestItem.aiVisibility >= 0.45,
  };
}

export interface SatisfactionOutcome {
  satisfaction: number;
  becameRegular: boolean;
  reviewText: string;
  reviewTone: 'positive' | 'neutral' | 'negative';
  womDelta: number;
}

/**
 * Step 3: Post-purchase true experience!
 * Buying is driven by perceived hype/AI; satisfaction is driven by TRUE quality, freshness, taste, and fair price.
 */
export function resolvePostPurchase(
  citizen: Citizen,
  item: ShopItemState,
  day: number,
  wasAiDriven: boolean,
  wasCurated: boolean,
  qualityCapBonus: number,
  comfortBonus: number,
): SatisfactionOutcome {
  const taste = computeTasteMatch(citizen, item);
  const effectiveQuality = Math.min(1, item.trueQuality * (0.65 + 0.35 * item.freshness) + qualityCapBonus);
  const priceRatio = item.playerPrice / Math.max(1, item.recommendedPrice);
  const priceFairness = Math.max(0, Math.min(1, 1.2 - (priceRatio - 0.85) * 1.15));

  // Hype Disappointment: high AI visibility + poor actual quality or greedy markup!
  const hypeDisappointment =
    item.aiVisibility >= 0.65 && (effectiveQuality < 0.55 || priceRatio > 1.2)
      ? 0.22
      : 0;

  const comfortTerm = comfortBonus < 0 ? comfortBonus * 0.45 : comfortBonus * 0.1;
  const satisfaction = Math.max(
    0,
    Math.min(
      1,
      0.44 * effectiveQuality +
        0.30 * taste +
        0.18 * priceFairness +
        comfortTerm -
        hypeDisappointment,
    ),
  );

  // Save persistent memory (keep last 8)
  citizen.visits += 1;
  citizen.memories.push({
    day,
    itemId: item.id,
    subCategoryId: item.subCategoryId,
    satisfaction,
    wasAiDriven,
    wasCurated,
  });
  if (citizen.memories.length > 8) citizen.memories.shift();

  // Trust & Regular conversion
  const prevRegular = citizen.isRegular;
  if (satisfaction >= 0.68) {
    citizen.shopTrust = Math.min(1, citizen.shopTrust + (wasCurated ? 0.22 : 0.14));
  } else if (satisfaction <= 0.42) {
    citizen.shopTrust = Math.max(-1, citizen.shopTrust - (wasAiDriven ? 0.18 : 0.24));
  } else {
    citizen.shopTrust = Math.min(1, citizen.shopTrust + 0.02);
  }

  if (!citizen.isRegular && citizen.shopTrust >= 0.55 && citizen.visits >= 2) {
    citizen.isRegular = true;
  } else if (citizen.isRegular && citizen.shopTrust < 0.15) {
    citizen.isRegular = false;
  }

  // Thematic AI Dependency Drift!
  // If an AI-heavy citizen gets disappointed by hyped AI item or delighted by a hidden curated gem, their mindset evolves.
  if (wasCurated && satisfaction >= 0.72 && item.aiVisibility < 0.35 && citizen.aiDependency > 0.15) {
    citizen.aiDependency = Math.max(0.1, citizen.aiDependency - 0.06);
    citizen.trustWeight = Math.min(0.5, citizen.trustWeight + 0.05);
  } else if (wasAiDriven && hypeDisappointment > 0 && citizen.aiDependency > 0.2) {
    citizen.aiDependency = Math.max(0.15, citizen.aiDependency - 0.05);
  }

  const womDelta = satisfaction >= 0.7 ? 0.055 : satisfaction <= 0.38 ? -0.065 : 0.005;

  let reviewText = '';
  let reviewTone: 'positive' | 'neutral' | 'negative' = 'neutral';
  if (satisfaction >= 0.74) {
    reviewTone = 'positive';
    if (item.isSignatureRecipe) {
      reviewText = `"${item.nameKo}", AI엔 안 뜨는데 진짜 미쳤어요! 친구들한테 다 말해야지.`;
    } else if (item.aiVisibility < 0.35) {
      reviewText = `AI 추천 목록엔 없던 "${item.nameKo}"인데 의외의 보물을 찾았네요!`;
    } else {
      reviewText = `"${item.nameKo}" 역시 기대한 대로 깔끔하고 만족스럽네요.`;
    }
  } else if (satisfaction <= 0.42) {
    reviewTone = 'negative';
    if (hypeDisappointment > 0) {
      reviewText = `AI 1위라고 줄 서서 샀는데 "${item.nameKo}" 생각보다 거품이 심하네요...`;
    } else if (item.freshness < 0.55) {
      reviewText = `"${item.nameKo}" 신선도 관리가 좀 아쉬웠어요.`;
    } else {
      reviewText = `"${item.nameKo}" 가격 대비 좀 아쉽네요. 다음엔 다른 데 가볼래요.`;
    }
  } else {
    reviewTone = 'neutral';
    reviewText = `"${item.nameKo}" 무난했어요. 실패는 없는 선택이네요.`;
  }

  return {
    satisfaction,
    becameRegular: !prevRegular && citizen.isRegular,
    reviewText,
    reviewTone,
    womDelta,
  };
}
