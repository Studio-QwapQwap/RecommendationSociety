/**
 * Adds newly measured weeks to every data/genrank/<corner>/<corner>_weekly.json and rebuilds what the game reads.
 *
 *   node scripts/update-genrank.mjs            fetch every week after the last one we have
 *   node scripts/update-genrank.mjs --check    no HTTP: condense the stored originals again and compare
 *
 * - Reads GENRANK_API_KEY from the environment (a deploy secret) or workers/genrank-proxy/.dev.vars. Never logs or stores it.
 * - A week is added to a corner only when every question of that corner was answered; otherwise the old file stays.
 * - Only rankings and sources are kept. The wording of the AI answers is never written anywhere.
 * Exit code: 0 nothing failed (new weeks or none yet), 1 a corner could not be updated and keeps its last weeks.
 */
import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const DATA = path.join(ROOT, 'data/genrank');
const BASE = 'https://www.genrank.com/api/v2';
const INTERVAL_MS = 3200;
const AI = {
  'serpapi/bing-copilot': 'copilot', 'serpapi/google-ai-mode': 'google_ai_mode', 'serpapi/google-ai-overview': 'google_overview',
  'serpapi/naver-ai-mode': 'naver_ai_tab', 'serpapi/naver-ai-overview': 'naver_briefing',
};
const FAMILY = { anthropic: 'claude', google: 'gemini', openai: 'chatgpt' };
const aiOf = (model) => AI[model] ?? FAMILY[model.split('/')[0]];
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const corners = fs.readdirSync(DATA).filter((c) => fs.existsSync(path.join(DATA, c, `${c}_weekly.json`)));
const fileOf = (c) => path.join(DATA, c, `${c}_weekly.json`);
const load = (c) => JSON.parse(fs.readFileSync(fileOf(c), 'utf8'));

/** The same product under another spelling, put together by hand (audio only). */
const aliasOf = (c) => {
  const p = path.join(DATA, c, 'entity_groups.json');
  return fs.existsSync(p) ? JSON.parse(fs.readFileSync(p, 'utf8')).map : {};
};

/** One stored or fetched response, cut down to who was named on which place and which pages were cited. */
export function condense(question, week, raw, alias = {}) {
  const answers = [];
  const entities = {};
  for (const r of raw.responses ?? []) {
    const ai = aiOf(r.model_id);
    if (!ai) continue;
    const picks = (r.entities ?? []).filter((e) => Number.isInteger(e.rank)).map((e) => ({ entity: alias[e.id] ?? e.id, rank: e.rank })).sort((a, b) => a.rank - b.rank)
      .filter((p, i, all) => all.findIndex((x) => x.entity === p.entity) === i);
    for (const e of r.entities ?? []) if (!alias[e.id]) entities[e.id] = e;
    answers.push({ question, week, ai, model_id: r.model_id, status: r.status, picks, sources: (r.citations ?? []).map((c) => ({ domain: c.domain, url: c.url })) });
  }
  return { answers, entities };
}

function check() {
  let bad = 0;
  let seen = 0;
  for (const c of corners) {
    for (const a of load(c).answers) {
      const p = path.join(DATA, c, 'raw', a.question, `${a.week}.json`);
      if (!fs.existsSync(p)) continue;
      seen++;
      const mine = condense(a.question, a.week, JSON.parse(fs.readFileSync(p, 'utf8')), aliasOf(c)).answers.find((x) => x.ai === a.ai);
      const key = (x) => x.picks.map((q) => `${q.rank}:${q.entity}`).sort().join();
      if (!mine || key(mine) !== key(a)) {
        bad++;
        if (bad < 6) console.log('다름', c, a.question, a.week, a.ai);
      }
    }
  }
  console.log(`답 ${seen}개를 원본에서 다시 추려 비교: 다른 것 ${bad}개`);
  process.exitCode = bad ? 1 : 0;
}

function readKey() {
  let key = process.env.GENRANK_API_KEY?.trim();
  const p = path.join(ROOT, 'workers/genrank-proxy/.dev.vars');
  if (!key && fs.existsSync(p)) key = fs.readFileSync(p, 'utf8').match(/^GENRANK_API_KEY[ \t]*=[ \t]*(.+)$/m)?.[1]?.trim().replace(/^["']|["']$/g, '');
  if (!key || key.includes('paste_your_key')) throw new Error('GENRANK_API_KEY가 없습니다.');
  return key;
}

let last = 0;
async function get(key, apiPath) {
  for (let attempt = 0; attempt < 3; attempt++) {
    await sleep(Math.max(0, last + INTERVAL_MS * (attempt * 3 + 1) - Date.now()));
    last = Date.now();
    let res;
    try {
      res = await fetch(BASE + apiPath, { headers: { Authorization: `Bearer ${key}`, Accept: 'application/json' }, redirect: 'manual', signal: AbortSignal.timeout(60_000) });
    } catch {
      continue;
    }
    if (res.status === 200) {
      const data = await res.json().catch(() => null);
      if (!Array.isArray(data?.responses)) throw new Error('GenRank 응답 형식 오류');
      return data;
    }
    if (res.status === 401 || res.status === 403) throw new Error(`HTTP ${res.status}: 인증 오류`);
    if (res.status === 404) return null;
  }
  throw new Error('GenRank 요청 재시도 3회 실패');
}

const nextWeek = (week) => new Date(Date.parse(week) + 7 * 86400000).toISOString().slice(0, 10);

async function update() {
  const key = readKey();
  let failed = false;
  let added = 0;
  const soon = new Date(Date.now() + 86400000).toISOString().slice(0, 10); // an edition is measured the day before its date
  const answered = new Map(); // the first question tells whether a week exists at all
  for (const c of corners) {
    const data = load(c);
    const usual = Object.values(data.entities).some((e) => e.type === 'product') ? 'product' : 'brand'; // a result does not say which
    for (let week = nextWeek(data.weeks.at(-1).week_start); week <= soon; week = nextWeek(week)) {
      if (answered.get(week) === false) break;
      const news = [];
      for (const q of data.questions) {
        const raw = await get(key, `/questions/${q.slug}/results?language=ko&week=${week}`);
        if (raw?.week_start !== week || !(raw.responses ?? []).some((r) => r.status === 'ok')) {
          if (!answered.has(week)) answered.set(week, false);
          break;
        }
        answered.set(week, true);
        news.push([q.slug, raw]);
      }
      if (news.length < data.questions.length) {
        if (answered.get(week)) {
          failed = true;
          console.log(`${c}: ${week} 주차를 다 받지 못해 지난 자료를 그대로 둡니다.`);
        } else console.log(`${week} 주차는 아직 없습니다.`);
        break;
      }
      const raw = news[0][1];
      const weights = Object.fromEntries((raw.models ?? []).map((m) => [aiOf(m.model_id ?? m.id), m.weight]).filter(([ai, w]) => ai && w != null));
      data.weeks.push({ week_start: week, methodology_version: raw.methodology_version, weights: Object.keys(weights).length ? weights : data.weeks.at(-1).weights });
      for (const [slug, one] of news) {
        const { answers, entities } = condense(slug, week, one, aliasOf(c));
        data.answers.push(...answers);
        for (const e of Object.values(entities)) data.entities[e.id] ??= { name: e.name, type: usual, genrank_page: `https://www.genrank.com/ko-kr/e/${e.slug}` };
      }
      data.retrieved = new Date().toISOString().slice(0, 10);
      const text = JSON.stringify(data) + '\n';
      if (text.includes(key)) throw new Error('자료에 키가 섞여 저장하지 않았습니다.');
      fs.writeFileSync(fileOf(c), text);
      added++;
      console.log(`${c}: ${week} 주차 추가 (질문 ${news.length}개)`);
    }
  }
  if (added) execFileSync(process.execPath, [path.join(ROOT, 'scripts/build-godot-genrank.mjs')], { stdio: 'inherit' });
  process.exitCode = failed ? 1 : 0;
}

if (process.argv.includes('--check')) check();
else update().catch((e) => { console.error(`중단: ${e.message}`); process.exitCode = 1; });
