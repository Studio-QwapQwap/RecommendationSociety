/**
 * GenRank.com API v2 collector: Korean audio questions x completed weeks.
 *
 *   node scripts/collect-genrank-audio.mjs [--max-new N]
 *
 * - Reads GENRANK_API_KEY from the environment or workers/genrank-proxy/.dev.vars. Never logs or stores it.
 * - Sends the key only to https://www.genrank.com/api/v2 (redirects are not followed).
 * - Lifetime budget of 70 HTTP requests (retries included), counted in manifest.json.
 * - Responses already stored under raw/ are never requested again.
 */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const OUT = path.join(ROOT, 'data/genrank/audio');
const MANIFEST = path.join(OUT, 'manifest.json');
const BASE = 'https://www.genrank.com/api/v2';
const COLLECTOR = 'scripts/collect-genrank-audio.mjs';
const MAX_CALLS = 70;
const MIN_INTERVAL_MS = 3200;
const MAX_RETRIES = 2;
const CATEGORY = 'products-electronics-audio';
const EXPECTED_SLUGS = [
  'electronics-audio-best-general',
  'electronics-audio-best-general-2',
  'electronics-audio-best-general-3',
  'electronics-audio-best-general-4',
  'noise-cancelling-headphones-available-ko',
  'headphones-sound-quality-ko',
];
const WEEKS = [
  '2026-10-25', '2026-11-01', '2026-11-08', '2026-11-15', '2026-11-22',
  '2026-11-29', '2026-12-06', '2026-12-13', '2026-12-20',
];

const argIdx = process.argv.indexOf('--max-new');
const maxNew = argIdx > 0 ? Number(process.argv[argIdx + 1]) : Infinity;
if (Number.isNaN(maxNew)) stop('--max-new 값이 숫자가 아닙니다.');

function stop(msg) {
  console.error(`중단: ${msg}`);
  process.exit(1);
}

function readKey() {
  let key = process.env.GENRANK_API_KEY?.trim();
  if (!key) {
    const p = path.join(ROOT, 'workers/genrank-proxy/.dev.vars');
    if (fs.existsSync(p)) {
      key = fs.readFileSync(p, 'utf8').match(/^GENRANK_API_KEY[ \t]*=[ \t]*(.+)$/m)?.[1]?.trim().replace(/^["']|["']$/g, '');
    }
  }
  if (!key || key.includes('paste_your_key')) stop('유효한 GENRANK_API_KEY가 없습니다.');
  return key;
}
const apiKey = readKey();

let manifest;
if (fs.existsSync(OUT)) {
  if (!fs.existsSync(MANIFEST)) stop('data/genrank/audio 가 이미 있지만 manifest.json 이 없습니다. 덮어쓰지 않습니다.');
  manifest = JSON.parse(fs.readFileSync(MANIFEST, 'utf8'));
  if (manifest.collector !== COLLECTOR) stop('이 스크립트가 만든 폴더가 아닙니다. 덮어쓰지 않습니다.');
} else {
  fs.mkdirSync(path.join(OUT, 'raw'), { recursive: true });
  manifest = {
    source: 'GenRank.com',
    kind: 'real',
    collector: COLLECTOR,
    api_base: BASE,
    language: 'ko',
    category: CATEGORY,
    weeks: WEEKS,
    questions: [],
    total_http_calls: 0,
    last_quota: null,
    files: [],
    http_log: [],
  };
}

function save() {
  const text = JSON.stringify(manifest, null, 2) + '\n';
  if (text.includes(apiKey)) stop('manifest에 키 문자열이 섞여 저장하지 않았습니다.');
  fs.writeFileSync(MANIFEST, text);
}

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
let lastCall = Date.parse(manifest.http_log.at(-1)?.at ?? 0) || 0;

/** Fetches one path into raw/<file>, or returns the stored copy. Returns parsed JSON or null on failure. */
async function get(apiPath, file, meta) {
  const abs = path.join(OUT, 'raw', file);
  if (fs.existsSync(abs)) return JSON.parse(fs.readFileSync(abs, 'utf8'));

  for (let attempt = 0; attempt <= MAX_RETRIES; attempt++) {
    if (manifest.total_http_calls >= MAX_CALLS) {
      save();
      stop(`호출 상한 ${MAX_CALLS}회에 도달했습니다.`);
    }
    await sleep(Math.max(0, lastCall + MIN_INTERVAL_MS - Date.now()));
    lastCall = Date.now();
    const at = new Date(lastCall).toISOString();
    manifest.total_http_calls++;
    save(); // Counted before sending, so a crash cannot hide a call.

    let status = 0;
    let body = '';
    let headers = new Headers();
    let networkError = null;
    try {
      const res = await fetch(`${BASE}${apiPath}`, {
        headers: { Authorization: `Bearer ${apiKey}`, Accept: 'application/json' },
        redirect: 'manual',
        signal: AbortSignal.timeout(60_000),
      });
      status = res.status;
      headers = res.headers;
      body = await res.text();
    } catch (e) {
      networkError = e.name;
    }
    if (body.includes(apiKey)) stop('응답에 키 문자열이 들어 있어 저장하지 않았습니다.');

    const quota = Object.fromEntries([...headers].filter(([k]) => /^x-(ratelimit|quota)/.test(k)));
    if (Object.keys(quota).length) manifest.last_quota = { at, ...quota };
    manifest.http_log.push({ at, path: apiPath, status, ...(networkError && { network_error: networkError }) });

    let json = null;
    try { json = JSON.parse(body); } catch { /* reported as a failure below */ }
    const ok = status === 200 && json !== null;
    const entry = {
      ...meta,
      request_path: `/api/v2${apiPath}`,
      collected_at: at,
      http_status: status,
      state: ok ? 'ok' : 'failed',
      file: ok ? `raw/${file}` : null,
      stale_since: headers.get('x-genrank-stale'),
      ...(!ok && { error: json?.error ?? networkError ?? 'invalid response' }),
    };
    manifest.files = manifest.files.filter((f) => f.request_path !== entry.request_path).concat(entry);
    if (ok) {
      fs.mkdirSync(path.dirname(abs), { recursive: true });
      fs.writeFileSync(abs, body); // Response text exactly as received.
    }
    save();
    console.log(`[${manifest.total_http_calls}/${MAX_CALLS}] ${status} ${apiPath}`);

    if (ok) return json;
    if (status === 401 || status === 403) stop(`HTTP ${status}: 인증 또는 권한 오류입니다.`);
    const retryable = status === 429 || status >= 500 || status === 0;
    if (!retryable || attempt === MAX_RETRIES) return null;
    const ra = headers.get('retry-after');
    const wait = ra ? (Number.isFinite(Number(ra)) ? Number(ra) * 1000 : Date.parse(ra) - Date.now()) : 10_000;
    if (wait > 300_000) stop('Retry-After가 5분보다 깁니다. 나중에 다시 실행해 주세요.');
    await sleep(Math.max(0, wait));
  }
  return null;
}

const list = await get(`/categories/${CATEGORY}/questions?language=ko&limit=200`, 'questions.json', { type: 'questions' });
const runs = await get('/runs?language=ko&weeks=26', 'runs.json', { type: 'runs' });
await get('/models?language=ko', 'models.json', { type: 'models' });
if (!list || !runs) stop('질문 목록 또는 runs를 받지 못했습니다.');

const found = list.questions ?? [];
const missing = EXPECTED_SLUGS.filter((s) => !found.some((q) => q.slug === s));
if (missing.length) stop(`질문 목록에 없는 slug: ${missing.join(', ')} / 실제: ${found.map((q) => q.slug).join(', ')}`);
manifest.questions = EXPECTED_SLUGS.map((s) => {
  const q = found.find((x) => x.slug === s);
  return { slug: s, text: q.text };
});
const completed = new Set((runs.runs ?? []).filter((r) => r.status === 'completed').map((r) => r.week_start));
const notDone = WEEKS.filter((w) => !completed.has(w));
if (notDone.length) stop(`완료로 확인되지 않은 주차: ${notDone.join(', ')}`);
save();

const jobs = [
  ...EXPECTED_SLUGS.flatMap((slug) => WEEKS.map((week) => [
    `/questions/${slug}/results?language=ko&week=${week}`, `${slug}/${week}.json`, { type: 'results', slug, week },
  ])),
  ...EXPECTED_SLUGS.map((slug) => [
    `/questions/${slug}/history?language=ko&weeks=26`, `${slug}/history.json`, { type: 'history', slug },
  ]),
].filter(([, file]) => !fs.existsSync(path.join(OUT, 'raw', file)));

for (const job of jobs.slice(0, maxNew)) await get(...job);

// Record each AI's state per stored week (no HTTP calls): empty answers stay marked as empty.
for (const f of manifest.files.filter((x) => x.type === 'results' && x.file)) {
  const r = JSON.parse(fs.readFileSync(path.join(OUT, f.file), 'utf8'));
  f.answers = r.responses.map((x) => ({
    model_id: x.model_id,
    status: x.status,
    has_text: Boolean(x.response_text),
    entities: x.entities?.length ?? 0,
    has_rank_1: (x.entities ?? []).some((e) => e.rank === 1),
  }));
}
// The API has no page-link field. A GenRank page URL is recorded only where an AI answer cited it.
delete manifest.source_page_links;
const cited = new Set(manifest.files.filter((x) => x.type === 'results' && x.file)
  .flatMap((f) => JSON.parse(fs.readFileSync(path.join(OUT, f.file), 'utf8')).responses)
  .flatMap((x) => (x.citations ?? []).map((c) => c.url)));
for (const q of manifest.questions) {
  const url = `https://www.genrank.com/ko-kr/q/${q.slug}`;
  q.genrank_page = cited.has(url) ? url : null;
}
save();
console.log(`끝. 누적 호출 ${manifest.total_http_calls}회.`, JSON.stringify(manifest.last_quota));
