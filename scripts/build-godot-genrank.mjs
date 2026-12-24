/**
 * Packs the public GenRank data of every corner for the Godot game.
 *
 *   node scripts/build-godot-genrank.mjs
 *
 * In:  data/genrank/<corner>/<corner>_weekly.json, data/genrank/<corner>/product_mapping_draft.json
 * Out: godot/data/genrank_<corner>.json
 * Each AI answer keeps its first five products as ids. Real product names stay out: the shop never shows them.
 */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const read = (p) => JSON.parse(fs.readFileSync(path.join(ROOT, p), 'utf8'));

const SCAN = 5;
// Only the AIs measured in every week; Copilot and Google AI Mode stopped at the end of November.
const AIS = { chatgpt: 'chatgpt', naver_briefing: 'naver_briefing', claude: 'claude', gemini: 'gemini', naver_ai_tab: 'naver_aitab', google_overview: 'google_aio' };
// Game product ids where the mapping uses another key.
const BRANDS = { cloudpod: 'rb-3', callbud: 'au-call', mute_zone: 'au-quiet', thrift_bean: 'au-bean', last_club: 'au-run', feather_hat: 'au-hat', bare_face: 'au-bare' };

for (const corner of ['audio', 'gaming', 'studio', 'daily']) {
  const weekly = read(`data/genrank/${corner}/${corner}_weekly.json`);
  const mapping = read(`data/genrank/${corner}/product_mapping_draft.json`);
  const sold = new Set(read(`godot/data/${corner}_products.json`).products.map((p) => p.id));

  // Customers ask only the questions our products are paired with, from the shop stage that first sells such a product.
  const homes = new Map();
  for (const p of mapping.products) if (p.question_home) homes.set(p.question_home, Math.min(p.stage, homes.get(p.question_home) ?? p.stage));
  // Some questions are answered with brands instead of products; those count where a product is paired with one.
  const paired = new Set(mapping.products.flatMap((p) => (p.candidates ?? []).flat().map((e) => e.entity)));
  const answers = {};
  for (const a of weekly.answers) {
    if (!AIS[a.ai] || !homes.has(a.question)) continue;
    const products = [...a.picks]
      .sort((x, y) => x.rank - y.rank)
      .map((p) => p.entity)
      .filter((id) => weekly.entities[id]?.type === 'product' || paired.has(id))
      .slice(0, SCAN);
    ((answers[a.week] ??= {})[a.question] ??= {})[AIS[a.ai]] = products;
  }

  const products = mapping.products
    .filter((p) => !p.untracked)
    .map((p) => {
      const id = BRANDS[p.key] ?? p.key;
      if (!sold.has(id)) throw new Error(`No game product for ${p.key}`);
      return {
        brand_id: id,
        stage: p.stage,
        questions: p.questions === 'all' ? [] : p.questions,
        candidates: p.candidates.map((group) => group.map((e) => e.entity)),
      };
    });

  const out = {
    source: weekly.source,
    retrieved: weekly.retrieved,
    mapping_status: mapping.status,
    questions: weekly.questions.filter((q) => homes.has(q.slug)).map((q) => ({ slug: q.slug, text: q.text, page: q.genrank_page, stage: homes.get(q.slug) })),
    weeks: weekly.weeks.map((w) => ({
      week_start: w.week_start,
      methodology_version: w.methodology_version,
      weights: Object.fromEntries(Object.entries(AIS).map(([src, id]) => [id, w.weights[src]])),
    })),
    products,
    answers,
  };
  fs.mkdirSync(path.join(ROOT, 'godot/data'), { recursive: true });
  fs.writeFileSync(path.join(ROOT, `godot/data/genrank_${corner}.json`), JSON.stringify(out) + '\n');
  console.log(`${corner}: ${out.weeks.length} weeks, ${products.length} products`);
}

// The chicken shop: whole brands instead of products. Shared places keep the same rank; names stay out here too.
{
  const weekly = read('data/genrank/chicken/chicken_weekly.json');
  const rivals = read('data/genrank/chicken/chicken_rivals.json');
  const answers = {};
  for (const a of weekly.answers) {
    if (!AIS[a.ai]) continue;
    (answers[a.week] ??= {})[AIS[a.ai]] = a.picks.filter((p) => p.rank <= SCAN).map((p) => [p.entity, p.rank]);
  }
  const out = {
    source: weekly.source,
    retrieved: weekly.retrieved,
    questions: weekly.questions.map((q) => ({ slug: q.slug, text: q.text, page: q.genrank_page })),
    weeks: weekly.weeks.map((w) => ({
      week_start: w.week_start,
      methodology_version: w.methodology_version,
      weights: Object.fromEntries(Object.entries(AIS).map(([src, id]) => [id, w.weights[src]])),
    })),
    groups: rivals.real_groups.map((g) => g.entities.map((e) => e.entity)),
    answers,
  };
  fs.writeFileSync(path.join(ROOT, 'godot/data/genrank_chicken.json'), JSON.stringify(out) + '\n');
  console.log(`chicken: ${out.weeks.length} weeks, ${out.groups.length} brands`);
}

// The café and the bakery: one question per reason to come in. Study cafés are not cafés here: they drop out and the rest move up.
// Skipped places close up the same way, and an answer without any places is left out.
for (const corner of ['cafe', 'bakery']) {
  const weekly = read(`data/genrank/${corner}/${corner}_weekly.json`);
  const rivals = read(`data/genrank/${corner}/${corner}_rivals.json`);
  const answers = {};
  let unranked = 0;
  for (const a of weekly.answers) {
    if (!AIS[a.ai]) continue;
    const picks = (a.picks ?? []).filter((p) => p.rank > 0 && !/스터디\s*카페|study\s*cafe/i.test(weekly.entities[p.entity]?.name ?? ''));
    if (!picks.length) {
      unranked += 1;
      continue;
    }
    ((answers[a.question] ??= {})[a.week] ??= {})[AIS[a.ai]] = picks
      .map((p) => [p.entity, 1 + picks.filter((q) => q.rank < p.rank).length])
      .filter((p) => p[1] <= SCAN)
      .sort((x, y) => x[1] - y[1]);
  }
  const out = {
    source: weekly.source,
    retrieved: weekly.retrieved,
    questions: weekly.questions.map((q) => ({ slug: q.slug, text: q.text, page: q.genrank_page })),
    weeks: weekly.weeks.map((w) => ({
      week_start: w.week_start,
      methodology_version: w.methodology_version,
      weights: Object.fromEntries(Object.entries(AIS).map(([src, id]) => [id, w.weights[src]])),
    })),
    groups: rivals.real_groups.map((g) => g.entities.map((e) => e.entity)),
    answers,
  };
  fs.writeFileSync(path.join(ROOT, `godot/data/genrank_${corner}.json`), JSON.stringify(out) + '\n');
  console.log(`${corner}: ${out.weeks.length} weeks, ${out.groups.length} brands, ${unranked} answers without a ranking`);
}
