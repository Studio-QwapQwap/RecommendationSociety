import type {
  AiSurfaceId,
  DataSourceStatus,
  GenRankHistoricalWeek,
  GenRankMarketSnapshot,
  GenRankNormalizedEntry,
  GenRankOriginalFact,
  HypePhase,
} from './types.ts';
import type { SeededRng } from './prng.ts';

/**
 * Korean GenRank.com v7.2 panel weights (6 AI surfaces verified from genrank.com/ko-kr).
 */
export const GENRANK_KO_SURFACES: Record<AiSurfaceId, { nameKo: string; weight: number }> = {
  chatgpt: { nameKo: 'ChatGPT', weight: 0.24 },
  naver_briefing: { nameKo: '네이버 AI 브리핑', weight: 0.22 },
  claude: { nameKo: 'Claude', weight: 0.18 },
  gemini: { nameKo: 'Gemini', weight: 0.15 },
  naver_aitab: { nameKo: '네이버 AI탭', weight: 0.11 },
  google_aio: { nameKo: '구글 AI 개요', weight: 0.10 },
};

export const AI_SURFACE_IDS = Object.keys(GENRANK_KO_SURFACES) as AiSurfaceId[];

/**
 * Raw subset of GenRank API v2.12.0 GET /categories/{key}/rankings response.
 */
export interface RawGenRankRankingRow {
  id: string;
  slug: string;
  name: string;
  rank: number;
  score: number;
  previous_rank: number | null;
}

export interface RawGenRankHistoryWeek {
  week_start: string;
  methodology_version: string | null;
  rankings: Array<{
    id: string;
    name: string;
    rank: number;
    score: number;
  }>;
}

export interface RawGenRankRankingsPayload {
  week_start: string;
  previous_week?: string | null;
  methodology_version?: string;
  rankings: RawGenRankRankingRow[];
  historyWeeks?: RawGenRankHistoryWeek[];
  matrixByEntityId?: Record<string, Partial<Record<AiSurfaceId, number>>>;
  topCitations?: string[];
}

function majorVersionOf(ver: string | null | undefined): string | null {
  if (!ver) return null;
  const m = ver.replace(/^v/i, '').split('.')[0];
  return m || null;
}

/**
 * Normalizes a live/cached GenRank API v2.12.0 payload into game-safe [0..1] signals.
 * Respects GenRank rule: scores are unbounded and MUST only be normalized within the same category & week.
 */
export function normalizeGenRankPayload(
  sourceKey: string,
  sourceType: 'category' | 'question',
  payload: RawGenRankRankingsPayload,
  status: DataSourceStatus,
  regionId = 'national',
): GenRankMarketSnapshot {
  const rows = [...payload.rankings].sort((a, b) => a.rank - b.rank);
  const maxScore = Math.max(1, rows[0]?.score ?? 1);

  // Compute per-surface max mention rate within the same category & week
  // so broad categories (e.g., 91 questions) preserve relative cross-AI divergence on [0..1] scale
  const maxBySurface = {} as Record<AiSurfaceId, number>;
  for (const s of AI_SURFACE_IDS) maxBySurface[s] = 0;
  if (payload.matrixByEntityId) {
    for (const row of rows.slice(0, 20)) {
      const m = payload.matrixByEntityId[row.id];
      if (!m) continue;
      for (const s of AI_SURFACE_IDS) {
        const v = m[s];
        if (typeof v === 'number' && v > maxBySurface[s]) maxBySurface[s] = v;
      }
    }
  }

  const entries: GenRankNormalizedEntry[] = rows.slice(0, 20).map((row) => {
    // Power-law compression preserves strong #1 concentration while keeping ranks 2-10 playable
    const rawRatio = Math.max(0, row.score) / maxScore;
    const aiVisibility = Math.min(1, Math.max(0.05, Math.pow(rawRatio, 0.72)));

    let trendMomentum = 0;
    if (row.previous_rank === null) {
      trendMomentum = row.rank <= 5 ? 0.55 : 0.25;
    } else {
      const rankDelta = row.previous_rank - row.rank; // positive = rose in rank
      trendMomentum = Math.max(-1, Math.min(1, rankDelta / 6));
    }

    const rawMatrix = payload.matrixByEntityId?.[row.id];
    const surfaceBias = {} as Record<AiSurfaceId, number>;
    for (const s of AI_SURFACE_IDS) {
      const val = rawMatrix?.[s];
      if (typeof val === 'number' && maxBySurface[s] > 0) {
        const rel = Math.pow(Math.max(0, val) / maxBySurface[s], 0.75);
        surfaceBias[s] = Math.max(0.05, Math.min(1, 0.55 * rel + 0.45 * aiVisibility));
      } else {
        surfaceBias[s] = aiVisibility;
      }
    }

    const originalFact: GenRankOriginalFact = {
      rank: row.rank,
      previousRank: row.previous_rank,
      realBrandName: row.name,
      score: row.score,
    };

    return {
      entityId: row.id,
      rank: row.rank,
      previousRank: row.previous_rank,
      aiVisibility,
      trendMomentum,
      surfaceBias,
      originalFact,
    };
  });

  const sourceUrl =
    sourceType === 'category'
      ? `https://www.genrank.com/ko-kr/c/${sourceKey}`
      : `https://www.genrank.com/ko-kr/q/${sourceKey}`;

  // Normalize chronological weekly history (oldest -> newest) with methodology-break detection!
  const historyWeeks: GenRankHistoricalWeek[] = [];
  if (Array.isArray(payload.historyWeeks) && payload.historyWeeks.length > 0) {
    let prevMajor: string | null = null;
    let prevRankMap = new Map<string, number>();

    for (const hw of payload.historyWeeks) {
      const curMajor = majorVersionOf(hw.methodology_version);
      const isMajorMethodBreak = Boolean(prevMajor && curMajor && prevMajor !== curMajor);
      const sorted = [...hw.rankings].sort((a, b) => a.rank - b.rank);
      const wMax = Math.max(1, sorted[0]?.score ?? 1);
      const nextRankMap = new Map<string, number>();

      const weekEntries: GenRankNormalizedEntry[] = sorted.slice(0, 15).map((r) => {
        nextRankMap.set(r.id, r.rank);
        const vis = Math.min(1, Math.max(0.05, Math.pow(Math.max(0, r.score) / wMax, 0.72)));
        const prevR = isMajorMethodBreak ? null : (prevRankMap.get(r.id) ?? null);
        const mom = prevR === null ? 0 : Math.max(-1, Math.min(1, (prevR - r.rank) / 5));
        const sb = {} as Record<AiSurfaceId, number>;
        for (const s of AI_SURFACE_IDS) sb[s] = vis;
        return {
          entityId: r.id,
          rank: r.rank,
          previousRank: prevR,
          unranked: false,
          aiVisibility: vis,
          trendMomentum: mom,
          surfaceBias: sb,
          originalFact: {
            rank: r.rank,
            previousRank: prevR,
            realBrandName: r.name,
            score: r.score,
          },
        };
      });

      historyWeeks.push({
        weekStart: hw.week_start,
        methodologyVersion: hw.methodology_version,
        isMajorMethodBreak,
        entries: weekEntries,
      });

      prevMajor = curMajor ?? prevMajor;
      prevRankMap = nextRankMap;
    }
  }

  return {
    sourceKey,
    sourceType,
    regionId,
    weekStart: payload.week_start,
    previousWeek: payload.previous_week ?? null,
    methodologyVersion: payload.methodology_version ?? 'v7.2',
    status,
    sourceAttribution: 'GenRank.com',
    sourceUrl,
    topCitations: payload.topCitations ?? ['blog.naver.com', 'map.naver.com', 'youtube.com'],
    entries,
    historyWeeks,
  };
}

/**
 * Verified 2026-12-20 (Week 52, v7.2) seed reference distributions observed from GenRank.com
 * Used ONLY as offline fallback when API proxy is unreachable (clearly tagged SIMULATION_FALLBACK).
 */
const VERIFIED_REFERENCE_CURVES: Record<string, RawGenRankRankingRow[]> = {
  'services-restaurant-brands': [
    { id: 'ref-1', slug: 'moms', name: '맘스터치', rank: 1, score: 111.0, previous_rank: 2 },
    { id: 'ref-2', slug: 'salady', name: '샐러디', rank: 2, score: 92.7, previous_rank: 3 },
    { id: 'ref-3', slug: 'burgerking', name: '버거킹', rank: 3, score: 92.4, previous_rank: 1 },
    { id: 'ref-4', slug: 'yeopddeok', name: '동대문 엽기떡볶이', rank: 4, score: 89.4, previous_rank: 4 },
    { id: 'ref-5', slug: 'bbq', name: 'BBQ', rank: 5, score: 87.6, previous_rank: 6 },
    { id: 'ref-6', slug: 'bhc', name: 'bhc', rank: 6, score: 86.1, previous_rank: 5 },
    { id: 'ref-7', slug: 'tanghwa', name: '탕화쿵푸마라탕', rank: 7, score: 85.0, previous_rank: 8 },
    { id: 'ref-8', slug: 'kyochon', name: '교촌치킨', rank: 8, score: 79.2, previous_rank: 7 },
    { id: 'ref-9', slug: 'sinjeon', name: '신전떡볶이', rank: 9, score: 77.2, previous_rank: 10 },
    { id: 'ref-10', slug: 'papajohns', name: '파파존스', rank: 10, score: 71.8, previous_rank: 9 },
  ],
  'places-cafes': [
    { id: 'cafe-1', slug: 'compose', name: '컴포즈커피', rank: 1, score: 194.1, previous_rank: 2 },
    { id: 'cafe-2', slug: 'twosome', name: '투썸', rank: 2, score: 170.5, previous_rank: 1 },
    { id: 'cafe-3', slug: 'mega', name: '메가커피', rank: 3, score: 126.3, previous_rank: 3 },
    { id: 'cafe-4', slug: 'paik', name: '빽다방', rank: 4, score: 126.1, previous_rank: 5 },
    { id: 'cafe-5', slug: 'sungsimdang', name: '성심당', rank: 5, score: 102.7, previous_rank: 6 },
    { id: 'cafe-6', slug: 'theventi', name: '더벤티', rank: 6, score: 99.0, previous_rank: 4 },
    { id: 'cafe-7', slug: 'starbucks', name: '스타벅스', rank: 7, score: 89.1, previous_rank: 7 },
    { id: 'cafe-8', slug: 'ediya', name: '이디야', rank: 8, score: 87.3, previous_rank: 8 },
    { id: 'cafe-9', slug: 'tlj', name: '뚜레쥬르', rank: 9, score: 86.1, previous_rank: 10 },
    { id: 'cafe-10', slug: 'paulbassett', name: '폴바셋', rank: 10, score: 71.3, previous_rank: 9 },
  ],
};

/**
 * Generates a deterministic offline fallback snapshot (clearly marked SIMULATION_FALLBACK)
 * that mimics real GenRank concentration curves & cross-AI variance.
 */
export function buildFallbackSnapshot(
  sourceKey: string,
  sourceType: 'category' | 'question',
  rng: SeededRng,
): GenRankMarketSnapshot {
  const ref = VERIFIED_REFERENCE_CURVES[sourceKey];
  const rankings: RawGenRankRankingRow[] = ref
    ? ref
    : Array.from({ length: 10 }, (_, idx) => {
        const rank = idx + 1;
        // Realistic power-law drop-off observed on GenRank.com
        const score = Number((120 * Math.pow(0.84, idx) + rng.range(-3, 3)).toFixed(1));
        const shift = rng.int(-2, 2);
        return {
          id: `${sourceKey}-sim-${rank}`,
          slug: `${sourceKey}-sim-${rank}`,
          name: `GenRank ${sourceKey} #${rank}`,
          rank,
          score: Math.max(10, score),
          previous_rank: Math.max(1, rank + shift),
        };
      });

  const matrixByEntityId: Record<string, Partial<Record<AiSurfaceId, number>>> = {};
  const maxScore = rankings[0]?.score ?? 100;
  for (const row of rankings) {
    const base = Math.pow(row.score / maxScore, 0.72);
    const m: Partial<Record<AiSurfaceId, number>> = {};
    for (const s of AI_SURFACE_IDS) {
      // Realistic cross-AI divergence (e.g. Naver Briefing vs ChatGPT vs Claude)
      m[s] = rng.clamp(base + rng.range(-0.18, 0.18), 0.05, 1);
    }
    matrixByEntityId[row.id] = m;
  }

  // Build a deterministic 8-week chronological offline fallback history (clearly marked SIMULATION_FALLBACK)
  // Each consecutive week rotates the surging #1 brand clearly so Day 1 vs Day 2 trends visibly shift!
  const fallbackDates = [
    '2026-11-01', '2026-11-08', '2026-11-15', '2026-11-22',
    '2026-11-29', '2026-12-06', '2026-12-13', '2026-12-20',
  ];
  const historyWeeks: RawGenRankHistoryWeek[] = fallbackDates.map((ws, wi) => {
    const ver = wi < 5 ? '4.3' : `7.${wi - 5}`;
    const topPool = Math.min(4, rankings.length);
    const surgingSlot = wi % Math.max(1, topPool);
    const coolingSlot = (wi + topPool - 1) % Math.max(1, topPool);
    const baseTop = rankings[0]?.score ?? 120;

    const shifted = rankings
      .map((r, ri) => {
        let score = r.score;
        if (ri === surgingSlot) {
          score = baseTop * 1.18;
        } else if (ri === coolingSlot && ri !== surgingSlot) {
          score = baseTop * 0.62;
        } else {
          score = r.score * (0.88 + ((wi * 3 + ri * 5) % 7) * 0.03);
        }
        return {
          id: r.id,
          name: r.name,
          score: Number(Math.max(12, score).toFixed(1)),
          rank: 0,
        };
      })
      .sort((a, b) => b.score - a.score)
      .map((r, idx) => ({ ...r, rank: idx + 1 }));
    return { week_start: ws, methodology_version: ver, rankings: shifted };
  });

  return normalizeGenRankPayload(
    sourceKey,
    sourceType,
    {
      week_start: '2026-12-20',
      previous_week: '2026-12-13',
      methodology_version: 'v7.2',
      rankings,
      historyWeeks,
      matrixByEntityId,
      topCitations: ['blog.naver.com', 'map.naver.com', 'youtube.com', 'tistory.com'],
    },
    'SIMULATION_FALLBACK',
  );
}

/**
 * Hyper-Trend Wave progression ("빠바바바박 떴다가 훅 시들해지는" extreme AI dependency cycle).
 * Returns next hypePhase, momentum, and remaining days.
 */
export function advanceHypeCycle(
  currentPhase: HypePhase,
  daysRemaining: number,
  baseAiVisibility: number,
  rng: SeededRng,
): { phase: HypePhase; daysRemaining: number; momentumShift: number } {
  if (daysRemaining > 1) {
    const shift =
      currentPhase === 'booming'
        ? 0.45
        : currentPhase === 'peaked'
          ? 0.15
          : currentPhase === 'crashing'
            ? -0.55
            : 0;
    return { phase: currentPhase, daysRemaining: daysRemaining - 1, momentumShift: shift };
  }

  // Transition state
  if (currentPhase === 'booming') {
    return { phase: 'peaked', daysRemaining: rng.int(1, 2), momentumShift: 0.2 };
  }
  if (currentPhase === 'peaked') {
    // The classic sudden post-hype crash!
    return { phase: 'crashing', daysRemaining: rng.int(2, 3), momentumShift: -0.6 };
  }
  if (currentPhase === 'crashing') {
    return { phase: 'normal', daysRemaining: 0, momentumShift: -0.1 };
  }

  // Normal items with high or mid AI visibility occasionally ignite a sudden viral AI boom
  if (baseAiVisibility >= 0.35 && rng.chance(0.11)) {
    return { phase: 'booming', daysRemaining: rng.int(2, 3), momentumShift: 0.55 };
  }
  return { phase: 'normal', daysRemaining: 0, momentumShift: rng.range(-0.08, 0.08) };
}
