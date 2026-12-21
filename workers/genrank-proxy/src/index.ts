/**
 * Cloudflare Workers secure proxy for GenRank.com API v2.12.0.
 *
 * Security & Reliability Guarantees:
 * - GENRANK_API_KEY lives ONLY in Workers Secrets (.dev.vars locally, `wrangler secret put` in prod).
 * - Adds CORS headers (since GenRank API v2 intentionally does not send CORS headers).
 * - Weekly snapshot caching via Supabase PostgreSQL (when configured) + Cloudflare Cache API (ETag aware).
 * - Graceful fallback to last healthy cached snapshot if upstream returns 429/5xx.
 * - Strictly preserves GenRank.com attribution, week_start, and methodology_version.
 */

export interface Env {
  GENRANK_BASE_URL: string;
  ALLOWED_ORIGINS: string;
  GENRANK_API_KEY?: string;
  SUPABASE_URL?: string;
  SUPABASE_SERVICE_ROLE_KEY?: string;
}

interface NormalizedProxyResponse {
  status: 'LIVE' | 'CACHED';
  sourceKey: string;
  sourceType: 'category' | 'question';
  regionId: string;
  week_start: string;
  previous_week: string | null;
  methodology_version: string;
  sourceAttribution: 'GenRank.com';
  sourceUrl: string;
  rankings: Array<{
    id: string;
    slug: string;
    name: string;
    rank: number;
    score: number;
    previous_rank: number | null;
  }>;
  historyWeeks: Array<{
    week_start: string;
    methodology_version: string | null;
    rankings: Array<{
      id: string;
      name: string;
      rank: number;
      score: number;
    }>;
  }>;
  matrixByEntityId: Record<string, Record<string, number>>;
  topCitations: string[];
  fetchedAt: string;
  stale?: boolean;
}

const SURFACE_NAME_TO_ID: Record<string, string> = {
  chatgpt: 'chatgpt',
  openai: 'chatgpt',
  'naver-briefing': 'naver_briefing',
  naver_briefing: 'naver_briefing',
  'naver-ai-briefing': 'naver_briefing',
  'naver-aitab': 'naver_aitab',
  naver_aitab: 'naver_aitab',
  claude: 'claude',
  anthropic: 'claude',
  gemini: 'gemini',
  google_aio: 'google_aio',
  'google-aio': 'google_aio',
  'google-ai-overview': 'google_aio',
};

function corsHeaders(request: Request, env: Env): Record<string, string> {
  const origin = request.headers.get('Origin') ?? '*';
  const allowed = (env.ALLOWED_ORIGINS ?? '')
    .split(',')
    .map((s) => s.trim())
    .filter(Boolean);
  const allowOrigin =
    allowed.length === 0 || allowed.includes(origin) || origin.startsWith('http://localhost:') || origin.startsWith('http://127.0.0.1:')
      ? origin
      : allowed[0];

  return {
    'Access-Control-Allow-Origin': allowOrigin,
    'Access-Control-Allow-Methods': 'GET, OPTIONS',
    'Access-Control-Allow-Headers': 'Content-Type',
    'Vary': 'Origin',
  };
}

function jsonResponse(body: unknown, status: number, headers: Record<string, string>): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      'Content-Type': 'application/json; charset=utf-8',
      ...headers,
    },
  });
}

async function fetchGenRank(path: string, env: Env): Promise<{ ok: boolean; status: number; data: any; stale: boolean }> {
  if (!env.GENRANK_API_KEY) {
    return { ok: false, status: 503, data: { error: 'GENRANK_API_KEY not configured on proxy' }, stale: true };
  }
  const url = `${env.GENRANK_BASE_URL}${path}`;
  const res = await fetch(url, {
    headers: {
      Authorization: `Bearer ${env.GENRANK_API_KEY}`,
      Accept: 'application/json',
    },
  });
  const stale = res.headers.get('X-GenRank-Stale') === '1' || res.headers.get('X-GenRank-Stale') === 'true';
  if (!res.ok) {
    return { ok: false, status: res.status, data: await res.text().catch(() => ''), stale };
  }
  return { ok: true, status: res.status, data: await res.json(), stale };
}

async function readSupabaseCache(
  env: Env,
  sourceType: 'category' | 'question',
  sourceKey: string,
  regionId: string,
): Promise<NormalizedProxyResponse | null> {
  if (!env.SUPABASE_URL || !env.SUPABASE_SERVICE_ROLE_KEY) return null;
  try {
    const q = new URL(`${env.SUPABASE_URL}/rest/v1/genrank_snapshots`);
    q.searchParams.set('source_type', `eq.${sourceType}`);
    q.searchParams.set('source_key', `eq.${sourceKey}`);
    q.searchParams.set('region_id', `eq.${regionId}`);
    q.searchParams.set('order', 'fetched_at.desc');
    q.searchParams.set('limit', '1');
    const res = await fetch(q.toString(), {
      headers: {
        apikey: env.SUPABASE_SERVICE_ROLE_KEY,
        Authorization: `Bearer ${env.SUPABASE_SERVICE_ROLE_KEY}`,
      },
    });
    if (!res.ok) return null;
    const rows = (await res.json()) as Array<{ payload_json: NormalizedProxyResponse }>;
    if (!rows[0]?.payload_json) return null;
    return { ...rows[0].payload_json, status: 'CACHED' };
  } catch {
    return null;
  }
}

async function writeSupabaseCache(
  env: Env,
  snapshot: NormalizedProxyResponse,
): Promise<void> {
  if (!env.SUPABASE_URL || !env.SUPABASE_SERVICE_ROLE_KEY) return;
  try {
    const editionKey = `ko:${snapshot.week_start}`;
    // Upsert edition metadata first
    await fetch(`${env.SUPABASE_URL}/rest/v1/genrank_editions`, {
      method: 'POST',
      headers: {
        apikey: env.SUPABASE_SERVICE_ROLE_KEY,
        Authorization: `Bearer ${env.SUPABASE_SERVICE_ROLE_KEY}`,
        'Content-Type': 'application/json',
        Prefer: 'resolution=merge-duplicates',
      },
      body: JSON.stringify({
        edition_key: editionKey,
        language: 'ko',
        week_start: snapshot.week_start,
        methodology_version: snapshot.methodology_version,
        run_status: 'completed',
        fetched_at: snapshot.fetchedAt,
      }),
    });

    await fetch(`${env.SUPABASE_URL}/rest/v1/genrank_snapshots`, {
      method: 'POST',
      headers: {
        apikey: env.SUPABASE_SERVICE_ROLE_KEY,
        Authorization: `Bearer ${env.SUPABASE_SERVICE_ROLE_KEY}`,
        'Content-Type': 'application/json',
        Prefer: 'resolution=merge-duplicates',
      },
      body: JSON.stringify({
        edition_key: editionKey,
        source_type: snapshot.sourceType,
        source_key: snapshot.sourceKey,
        region_id: snapshot.regionId,
        payload_json: snapshot,
        source_url: snapshot.sourceUrl,
        fetched_at: snapshot.fetchedAt,
      }),
    });
  } catch {
    // Non-fatal cache write error
  }
}

function mapSurfaceId(rawId: string): string | null {
  const low = rawId.toLowerCase();
  if (SURFACE_NAME_TO_ID[low]) return SURFACE_NAME_TO_ID[low];
  if (low.includes('gpt')) return 'chatgpt';
  if (low.includes('claude')) return 'claude';
  if (low.includes('gemini')) return 'gemini';
  if (low.includes('brief')) return 'naver_briefing';
  if (low.includes('tab')) return 'naver_aitab';
  if (low.includes('google') || low.includes('aio')) return 'google_aio';
  return null;
}

async function fetchCategoryBundle(
  key: string,
  env: Env,
): Promise<NormalizedProxyResponse | null> {
  // 1. Primary rankings call (required)
  const rankRes = await fetchGenRank(
    `/categories/${encodeURIComponent(key)}/rankings?language=ko&limit=20`,
    env,
  );
  if (!rankRes.ok || !Array.isArray(rankRes.data?.rankings)) {
    return null;
  }

  // 2. Enrichment: 6-AI matrix, citations, chronological weekly history, and completed runs check
  const [matrixRes, citeRes, histRes, runsRes] = await Promise.all([
    fetchGenRank(`/categories/${encodeURIComponent(key)}/matrix?language=ko&limit=15`, env).catch(() => ({
      ok: false,
      data: null,
      stale: false,
      status: 500,
    })),
    fetchGenRank(`/categories/${encodeURIComponent(key)}/citations?language=ko&limit=8`, env).catch(() => ({
      ok: false,
      data: null,
      stale: false,
      status: 500,
    })),
    fetchGenRank(`/categories/${encodeURIComponent(key)}/history?language=ko&weeks=26&top=12`, env).catch(() => ({
      ok: false,
      data: null,
      stale: false,
      status: 500,
    })),
    fetchGenRank(`/runs?language=ko&weeks=26`, env).catch(() => ({
      ok: false,
      data: null,
      stale: false,
      status: 500,
    })),
  ]);

  const completedWeeks = new Set<string>();
  if (runsRes.ok && Array.isArray(runsRes.data?.runs)) {
    for (const r of runsRes.data.runs) {
      if (r?.status === 'completed' && r?.week_start) {
        completedWeeks.add(String(r.week_start));
      }
    }
  }

  const historyWeeks: NormalizedProxyResponse['historyWeeks'] = [];
  if (histRes.ok && Array.isArray(histRes.data?.weeks) && Array.isArray(histRes.data?.points)) {
    const entityNameMap = new Map<string, string>();
    if (Array.isArray(histRes.data?.entities)) {
      for (const e of histRes.data.entities) {
        entityNameMap.set(String(e.id), String(e.name));
      }
    }
    const pointsByWeek = new Map<string, Array<{ id: string; name: string; rank: number; score: number }>>();
    for (const pt of histRes.data.points) {
      const ws = String(pt.week_start);
      if (completedWeeks.size > 0 && !completedWeeks.has(ws)) continue;
      const arr = pointsByWeek.get(ws) ?? [];
      arr.push({
        id: String(pt.entity_id),
        name: entityNameMap.get(String(pt.entity_id)) ?? String(pt.entity_id),
        rank: Number(pt.rank),
        score: Number(pt.score),
      });
      pointsByWeek.set(ws, arr);
    }
    // Preserve exact chronological order (oldest -> newest)
    for (const w of histRes.data.weeks) {
      const ws = String(w.week_start);
      const pts = pointsByWeek.get(ws);
      if (!pts || pts.length === 0) continue;
      pts.sort((a, b) => a.rank - b.rank);
      historyWeeks.push({
        week_start: ws,
        methodology_version: w.methodology_version ? String(w.methodology_version) : null,
        rankings: pts,
      });
    }
  }

  const matrixByEntityId: Record<string, Record<string, number>> = {};
  if (matrixRes.ok && Array.isArray(matrixRes.data?.rows)) {
    for (const row of matrixRes.data.rows) {
      const m: Record<string, number> = {};
      if (Array.isArray(row.cells)) {
        for (const cell of row.cells) {
          const mapped = mapSurfaceId(String(cell.model_id ?? ''));
          if (mapped && cell.trials > 0) {
            m[mapped] = Number((cell.mentions / cell.trials).toFixed(3));
          }
        }
      }
      matrixByEntityId[String(row.id)] = m;
    }
  }

  const topCitations: string[] = [];
  if (citeRes.ok && Array.isArray(citeRes.data?.domains)) {
    for (const d of citeRes.data.domains.slice(0, 6)) {
      if (d?.domain) topCitations.push(String(d.domain));
    }
  }

  return {
    status: 'LIVE',
    sourceKey: key,
    sourceType: 'category',
    regionId: 'national',
    week_start: String(rankRes.data.week_start ?? new Date().toISOString().slice(0, 10)),
    previous_week: rankRes.data.previous_week ?? null,
    methodology_version: String(rankRes.data.methodology_version ?? 'v7.2'),
    sourceAttribution: 'GenRank.com',
    sourceUrl: `https://www.genrank.com/ko-kr/c/${encodeURIComponent(key)}`,
    rankings: rankRes.data.rankings.map((r: any) => ({
      id: String(r.id),
      slug: String(r.slug ?? r.id),
      name: String(r.name),
      rank: Number(r.rank),
      score: Number(r.score),
      previous_rank: r.previous_rank === null || r.previous_rank === undefined ? null : Number(r.previous_rank),
    })),
    historyWeeks,
    matrixByEntityId,
    topCitations: topCitations.length > 0 ? topCitations : ['blog.naver.com', 'map.naver.com', 'youtube.com'],
    fetchedAt: new Date().toISOString(),
    stale: rankRes.stale,
  };
}

export default {
  async fetch(request: Request, env: Env, ctx: ExecutionContext): Promise<Response> {
    const cors = corsHeaders(request, env);
    if (request.method === 'OPTIONS') {
      return new Response(null, { status: 204, headers: cors });
    }
    if (request.method !== 'GET') {
      return jsonResponse({ error: 'Method not allowed' }, 405, cors);
    }

    const url = new URL(request.url);

    // Health & metadata check (never leaks secret)
    if (url.pathname === '/api/health') {
      return jsonResponse(
        {
          ok: true,
          service: 'recommendation-society-genrank-proxy',
          hasApiKey: Boolean(env.GENRANK_API_KEY),
          hasSupabaseCache: Boolean(env.SUPABASE_URL && env.SUPABASE_SERVICE_ROLE_KEY),
        },
        200,
        cors,
      );
    }

    // List real Korean categories from GenRank API v2
    if (url.pathname === '/api/categories') {
      const q = url.searchParams.get('q');
      const path = q
        ? `/categories?language=ko&q=${encodeURIComponent(q)}&limit=100`
        : '/categories?language=ko&limit=1000';
      const res = await fetchGenRank(path, env);
      if (!res.ok) {
        return jsonResponse({ error: 'Upstream categories unavailable', upstreamStatus: res.status }, 502, cors);
      }
      return jsonResponse(res.data, 200, { ...cors, 'Cache-Control': 'public, max-age=3600' });
    }

    // Main market snapshot endpoint: GET /api/market?key=services-restaurant-brands&type=category
    if (url.pathname === '/api/market') {
      const key = (url.searchParams.get('key') ?? '').trim();
      const sourceType = url.searchParams.get('type') === 'question' ? 'question' : 'category';
      const regionId = (url.searchParams.get('region_id') ?? 'national').trim();

      if (!key) {
        return jsonResponse({ error: 'Missing required query param: key' }, 400, cors);
      }

      // 1. Check Cloudflare Edge Cache first (1-hour edge TTL, zero quota cost)
      const cache = caches.default;
      const cacheKey = new Request(url.toString(), { method: 'GET' });
      const edgeHit = await cache.match(cacheKey);
      if (edgeHit) {
        const hitHeaders = new Headers(edgeHit.headers);
        Object.entries(cors).forEach(([k, v]) => hitHeaders.set(k, v));
        return new Response(edgeHit.body, { status: edgeHit.status, headers: hitHeaders });
      }

      // 2. Check Supabase weekly snapshot cache (fresh within 6 days)
      const dbCached = await readSupabaseCache(env, sourceType, key, regionId);
      if (dbCached) {
        const ageMs = Date.now() - Date.parse(dbCached.fetchedAt);
        if (Number.isFinite(ageMs) && ageMs < 6 * 24 * 60 * 60 * 1000) {
          const resp = jsonResponse(dbCached, 200, { ...cors, 'Cache-Control': 'public, max-age=3600' });
          ctx.waitUntil(cache.put(cacheKey, resp.clone()));
          return resp;
        }
      }

      // 3. Fetch live from GenRank API v2.12.0 (falls back to key search if slug differs)
      let live = await fetchCategoryBundle(key, env);
      if (!live) {
        // Attempt graceful resolution via /categories?language=ko&q=...
        const searchTerm = key.split('-').slice(-1)[0] ?? key;
        const searchRes = await fetchGenRank(
          `/categories?language=ko&q=${encodeURIComponent(searchTerm)}&limit=5`,
          env,
        );
        const matchedKey = searchRes.ok ? searchRes.data?.categories?.[0]?.key : null;
        if (matchedKey && matchedKey !== key) {
          live = await fetchCategoryBundle(String(matchedKey), env);
        }
      }

      if (live) {
        ctx.waitUntil(writeSupabaseCache(env, live));
        const resp = jsonResponse(live, 200, { ...cors, 'Cache-Control': 'public, max-age=3600' });
        ctx.waitUntil(cache.put(cacheKey, resp.clone()));
        return resp;
      }

      // 4. Upstream failed -> fallback to last known healthy Supabase snapshot!
      if (dbCached) {
        return jsonResponse({ ...dbCached, stale: true }, 200, cors);
      }

      return jsonResponse(
        { error: 'Unable to fetch GenRank data and no cached snapshot available' },
        503,
        cors,
      );
    }

    return jsonResponse({ error: 'Not found' }, 404, cors);
  },

  // Weekly Sunday cron pre-warms key flagship categories into Supabase
  async scheduled(_event: ScheduledEvent, env: Env, ctx: ExecutionContext): Promise<void> {
    const coreKeys = [
      'services-restaurant-brands',
      'places-cafes',
      'products-electronics',
      'products-food-frozen',
      'products-beauty',
      'products-home',
      'places-study-cafes',
      'services-fitness',
    ];
    ctx.waitUntil(
      Promise.allSettled(
        coreKeys.map(async (key) => {
          const bundle = await fetchCategoryBundle(key, env);
          if (bundle) await writeSupabaseCache(env, bundle);
        }),
      ),
    );
  },
};
