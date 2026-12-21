import type { GenRankMarketSnapshot, SectorPack } from '../sim/types.ts';
import {
  buildFallbackSnapshot,
  normalizeGenRankPayload,
  type RawGenRankRankingsPayload,
} from '../sim/genrank.ts';
import { createRng } from '../sim/prng.ts';

interface ProxyMarketResponse extends RawGenRankRankingsPayload {
  status: 'LIVE' | 'CACHED';
  sourceKey: string;
  sourceType: 'category' | 'question';
  regionId: string;
  sourceUrl?: string;
}

const DEFAULT_PROXY_URL = import.meta.env.VITE_API_PROXY_URL || 'http://127.0.0.1:8787';
const LOCAL_CACHE_PREFIX = 'recsoc_genrank_cache_v2_';
const LOCAL_CACHE_TTL_MS = 1000 * 60 * 60 * 12; // 12 hours browser cache

function readLocalCache(key: string): GenRankMarketSnapshot | null {
  try {
    const raw = localStorage.getItem(`${LOCAL_CACHE_PREFIX}${key}`);
    if (!raw) return null;
    const parsed = JSON.parse(raw) as { savedAt: number; snapshot: GenRankMarketSnapshot };
    if (Date.now() - parsed.savedAt > LOCAL_CACHE_TTL_MS) return null;
    return { ...parsed.snapshot, status: 'CACHED' };
  } catch {
    return null;
  }
}

function writeLocalCache(key: string, snapshot: GenRankMarketSnapshot): void {
  try {
    localStorage.setItem(
      `${LOCAL_CACHE_PREFIX}${key}`,
      JSON.stringify({ savedAt: Date.now(), snapshot }),
    );
  } catch {
    // Ignore quota errors
  }
}

/**
 * Fetches normalized GenRank market snapshot from the secure Cloudflare Workers proxy.
 * NEVER touches GENRANK_API_KEY in the browser.
 * Fallback chain: Workers LIVE -> Workers/Local CACHED -> Verified Offline SIMULATION_FALLBACK.
 */
export async function fetchSectorMarketSnapshot(
  pack: SectorPack,
  seed: number,
  forceRefresh = false,
): Promise<GenRankMarketSnapshot> {
  const key = pack.genrankPrimaryKey;
  const type = pack.genrankPrimaryType;

  if (!forceRefresh) {
    const cached = readLocalCache(key);
    if (cached) return cached;
  }

  try {
    const controller = new AbortController();
    const timer = window.setTimeout(() => controller.abort(), 4500);
    const url = `${DEFAULT_PROXY_URL.replace(/\/$/, '')}/api/market?key=${encodeURIComponent(key)}&type=${encodeURIComponent(type)}`;
    const res = await fetch(url, { signal: controller.signal });
    window.clearTimeout(timer);

    if (res.ok) {
      const body = (await res.json()) as ProxyMarketResponse;
      if (Array.isArray(body.rankings) && body.rankings.length > 0) {
        const snap = normalizeGenRankPayload(
          body.sourceKey || key,
          body.sourceType || type,
          body,
          body.status === 'CACHED' ? 'CACHED' : 'LIVE',
          body.regionId || 'national',
        );
        if (body.sourceUrl) snap.sourceUrl = body.sourceUrl;
        writeLocalCache(key, snap);
        return snap;
      }
    }
  } catch {
    // Proxy unreachable or offline — safely fall back below
  }

  // Last-known local cache even if expired before simulation fallback
  const staleCache = readLocalCache(key);
  if (staleCache) return staleCache;

  return buildFallbackSnapshot(key, type, createRng(seed));
}
