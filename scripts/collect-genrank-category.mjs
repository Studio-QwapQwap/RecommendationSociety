/**
 * GenRank.com API v2 collector: Korean questions of any category x completed weeks.
 *
 *   node scripts/collect-genrank-category.mjs --out gaming --max-calls 200 --parent products-electronics
 *   node scripts/collect-genrank-category.mjs --out gaming --max-calls 200 --category key1,key2 --list-only
 *   node scripts/collect-genrank-category.mjs --out gaming --max-calls 200 --category key1,key2
 *   node scripts/collect-genrank-category.mjs --out gaming --check-key
 *
 * --out            folder name under data/genrank/
 * --max-calls      lifetime budget of HTTP requests for that folder (retries included), counted in manifest.json
 * --parent         only fetch this category's info (sub-category list) into raw/category-<key>.json
 * --category       comma-separated category keys whose questions are merged
 * --list-only      stop after the question lists
 * --active-only    skip questions whose status is not "active" (retired ones)
 * --questions      comma-separated slugs: collect results only for these questions of the merged list (default: all)
 * --max-questions  collect no results when there are more questions to collect than this (default 16)
 * --check-key      no HTTP calls: report whether any collected file contains the API key
 *
 * - Reads GENRANK_API_KEY from the environment or workers/genrank-proxy/.dev.vars. Never logs or stores it.
 * - Sends the key only to https://www.genrank.com/api/v2 (redirects are not followed).
 * - Responses already stored under raw/ are never requested again.
 */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { parseArgs } from 'node:util';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const DATA = path.join(ROOT, 'data/genrank');
const BASE = 'https://www.genrank.com/api/v2';
const COLLECTOR = 'scripts/collect-genrank-category.mjs';
const MIN_INTERVAL_MS = 3200;
const MAX_RETRIES = 2;
const SAFE_NAME = /^[a-z0-9][a-z0-9_-]*$/i;
const WEEKS = [
  '2026-10-25', '2026-11-01', '2026-11-08', '2026-11-15', '2026-11-22',
  '2026-11-29', '2026-12-06', '2026-12-13', '2026-12-20',
];

function stop(msg) {
  console.error(`중단: ${msg}`);
  process.exit(1);
}

const { values: args } = parseArgs({
  options: {
    out: { type: 'string' },
    'max-calls': { type: 'string' },
    parent: { type: 'string' },
    category: { type: 'string' },
    'list-only': { type: 'boolean', default: false },
    'active-only': { type: 'boolean', default: false },
    questions: { type: 'string' },
    'max-questions': { type: 'string', default: '16' },
    'check-key': { type: 'boolean', default: false },
  },
});
if (!SAFE_NAME.test(args.out ?? '') || args.out === 'audio') stop('--out 에 새 폴더 이름이 필요합니다(audio 제외).');
const OUT = path.join(DATA, args.out);
const MANIFEST = path.join(OUT, 'manifest.json');
const MAX_CALLS = Number(args['max-calls']);
const MAX_QUESTIONS = Number(args['max-questions']);
const CATEGORIES = args.category?.split(',') ?? [];
const ONLY = args.questions === undefined ? null : [...new Set(args.questions.split(',').map((s) => s.trim()))];
if (ONLY && !ONLY.every((s) => SAFE_NAME.test(s))) stop('--questions 의 slug 형식이 잘못되었습니다.');
if (![...CATEGORIES, ...(args.parent ? [args.parent] : [])].every((c) => SAFE_NAME.test(c))) stop('카테고리 키 형식이 잘못되었습니다.');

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

if (args['check-key']) {
  const inOut = fs.readdirSync(OUT, { recursive: true, withFileTypes: true })
    .filter((d) => d.isFile()).map((d) => path.join(d.parentPath, d.name));
  const top = fs.readdirSync(DATA, { withFileTypes: true }).filter((d) => d.isFile()).map((d) => path.join(DATA, d.name));
  const targets = [...inOut, ...top, fileURLToPath(import.meta.url)];
  const hit = targets.some((f) => fs.readFileSync(f).includes(apiKey));
  console.log(`파일 ${targets.length}개 검사, 키 문자열: ${hit ? '있다' : '없다'}`);
  process.exit(hit ? 1 : 0);
}

if (!Number.isInteger(MAX_CALLS) || MAX_CALLS < 1) stop('--max-calls 에 1 이상의 정수가 필요합니다.');
if (!Number.isInteger(MAX_QUESTIONS) || MAX_QUESTIONS < 1) stop('--max-questions 에 1 이상의 정수가 필요합니다.');
if (!args.parent && !CATEGORIES.length) stop('--parent 또는 --category 가 필요합니다.');

let manifest;
if (fs.existsSync(OUT)) {
  if (!fs.existsSync(MANIFEST)) stop(`data/genrank/${args.out} 가 이미 있지만 manifest.json 이 없습니다. 덮어쓰지 않습니다.`);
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
    categories: [],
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
    const ok = status === 200 && json !== null && !networkError;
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

async function finish(note) {
  save();
  console.log(`${note} 누적 호출 ${manifest.total_http_calls}회.`, JSON.stringify(manifest.last_quota));
  await sleep(300); // Lets fetch handles close first; exiting at once trips a libuv assertion on Windows.
  process.exit(0);
}

if (args.parent) {
  const info = await get(`/categories/${args.parent}?language=ko`, `category-${args.parent}.json`, { type: 'category', category: args.parent });
  if (!info) stop('카테고리 정보를 받지 못했습니다.');
  await finish('카테고리 정보 저장.');
}

const merged = new Map();
for (const category of CATEGORIES) {
  const list = await get(`/categories/${category}/questions?language=ko&limit=200`, `questions-${category}.json`, { type: 'questions', category });
  if (!list) stop(`질문 목록을 받지 못했습니다: ${category}`);
  for (const q of list.questions ?? []) {
    if (!SAFE_NAME.test(q.slug)) stop('slug 형식이 예상과 다릅니다.');
    if (args['active-only'] && q.status !== 'active') continue;
    const seen = merged.get(q.slug);
    if (seen) seen.categories.push(category);
    else merged.set(q.slug, { slug: q.slug, text: q.text, categories: [category] });
  }
}
manifest.categories = CATEGORIES;
manifest.questions = [...merged.values()].map((q) => ({
  ...q, genrank_page: manifest.questions.find((x) => x.slug === q.slug)?.genrank_page ?? null,
}));
save();
for (const q of manifest.questions) console.log(`${q.categories.join('+')}\t${q.slug}\t${q.text}`);
const missing = (ONLY ?? []).filter((slug) => !merged.has(slug));
if (missing.length) stop(`합친 질문 목록에 없는 slug입니다: ${missing.join(', ')}`);
const selected = ONLY ? manifest.questions.filter((q) => ONLY.includes(q.slug)) : manifest.questions;
if (args['list-only']) await finish(`질문 ${merged.size}개.`);
if (selected.length > MAX_QUESTIONS) await finish(`질문 ${selected.length}개가 상한 ${MAX_QUESTIONS}개를 넘어 결과를 받지 않았습니다.`);

const jobs = [
  ...selected.flatMap(({ slug }) => WEEKS.map((week) => [
    `/questions/${slug}/results?language=ko&week=${week}`, `${slug}/${week}.json`, { type: 'results', slug, week },
  ])),
  ...selected.map(({ slug }) => [
    `/questions/${slug}/history?language=ko&weeks=26`, `${slug}/history.json`, { type: 'history', slug },
  ]),
];
for (const job of jobs) await get(...job);

// Record each AI's state per stored week (no HTTP calls): empty answers stay marked as empty.
const cited = new Set();
for (const f of manifest.files.filter((x) => x.type === 'results' && x.file)) {
  const { responses = [] } = JSON.parse(fs.readFileSync(path.join(OUT, f.file), 'utf8'));
  f.answers = responses.map((x) => ({
    model_id: x.model_id,
    status: x.status,
    has_text: Boolean(x.response_text),
    entities: x.entities?.length ?? 0,
    has_rank_1: (x.entities ?? []).some((e) => e.rank === 1),
  }));
  for (const c of responses.flatMap((x) => x.citations ?? [])) cited.add(c.url);
}
// A GenRank page URL is recorded only where an AI answer cited it.
for (const q of manifest.questions) {
  const url = `https://www.genrank.com/ko-kr/q/${q.slug}`;
  q.genrank_page = cited.has(url) ? url : null;
}
await finish('끝.');
