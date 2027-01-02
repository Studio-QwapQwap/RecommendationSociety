/**
 * Builds the public pages around the game: the front page, what ten weeks of answers show (facts/), one page for every
 * kind of shop (shop/) and one for every question the AIs were asked (q/).
 *
 *   SITE_URL=https://… node scripts/build-site.mjs
 *
 * In:  data/genrank/<corner>/<corner>_weekly.json, site/ (style, fonts, pictures), dist-godot/ (the exported game, if there)
 * Out: dist-site/  (index.html, facts/, shop/<shop>/, q/<question>/, play/, 404.html, sitemap.xml, robots.txt)
 * Only who was named on which place is shown, never the wording of an answer.
 */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const OUT = path.join(ROOT, 'dist-site');
const SITE = (process.env.SITE_URL ?? 'http://127.0.0.1:8792').replace(/\/$/, '');
if (!process.env.SITE_URL) console.log(`SITE_URL이 없어 ${SITE} 로 만듭니다. 공개할 때는 실제 주소를 넣어야 합니다.`);

const { runDay, resultOf } = await import(new URL('../site/trial.js', import.meta.url));
const AIS = [['chatgpt', 'ChatGPT'], ['naver_briefing', '네이버 AI 브리핑'], ['claude', 'Claude'], ['gemini', 'Gemini'], ['naver_ai_tab', '네이버 AI탭'], ['google_overview', '구글 AI 개요']];
const CORNERS = [
  ['chicken', '치킨집', 'chicken'], ['pizza', '피자집', 'pizza'], ['burger', '햄버거집', 'burger'], ['tteokbokki', '떡볶이집', 'tteok'], ['cafe', '카페', 'coffee'], ['bakery', '빵집', 'bakery'], ['hair', '미용실', 'hair'], ['gym', '헬스장', 'gym'],
  ['audio', '이어폰과 헤드폰', 'electronics'], ['gaming', '게임 기기', 'electronics'], ['studio', '카메라와 방송 장비', 'electronics'], ['daily', '일상 기기', 'electronics'],
];
const SHOPS = [
  ['chicken', '치킨집', '튀기고, 양념하고, 식탁으로 날라요. 토핑을 섞어 내 메뉴도 만들어요.'],
  ['pizza', '화덕 피자집', '입맛이 다른 네 사람이 한 판을 나눠 먹어요. 칸을 나누고, 화덕의 불을 돌봐요.'],
  ['burger', '수제 버거집', '손님마다 다른 쪽지를 보고 버거를 쌓아요. 철판에서 고기를 뒤집고, 점심시간을 버텨요.'],
  ['tteok', '골목 떡볶이집', '커다란 판 두 개를 졸이고 저어요. 학교가 끝나면 학생들이 컵떡볶이를 먹으러 몰려와요.'],
  ['coffee', '카페', '커피를 두 잔씩 뽑아요. 손님마다 AI에게 다른 질문을 하고 와요.'],
  ['bakery', '빵집', '내일 구울 반죽을 전날 저녁에 정해요. 남은 빵은 마감 전에 싸게 팔아요.'],
  ['hair', '동네 미용실', '아침에 예약표를 짜고, 손님에게 두 가지를 물어보고, 약이 스며드는 동안 옆 손님 머리를 자르고 감겨 줘요.'],
  ['gym', '동네 헬스장', '운동 코스를 짜고 기구를 놓아요. 저녁이면 줄이 길어지고, 흔들리는 회원 곁에서 박자를 세어 줘요.'],
  ['electronics', '전자기기 매장', '순위를 보고 발주하고, 매대를 직접 놓아요. 순위에 없는 숨은 물건도 있어요.'],
];

const esc = (s) => String(s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]);
const dayOf = (w) => { const [y, m, d] = w.split('-').map(Number); return `${y}년 ${m}월 ${d}일`; };
const short = (w) => { const [, m, d] = w.split('-').map(Number); return `${m}/${d}`; };
const write = (p, text) => { fs.mkdirSync(path.dirname(path.join(OUT, p)), { recursive: true }); fs.writeFileSync(path.join(OUT, p), text); };
const safeUrl = (u) => (/^https:\/\/www\.genrank\.com\//.test(u ?? '') ? esc(encodeURI(decodeURI(u))) : 'https://www.genrank.com/ko-kr');

const corners = CORNERS.map(([id, name, shop]) => ({ id, name, shop, ...JSON.parse(fs.readFileSync(path.join(ROOT, `data/genrank/${id}/${id}_weekly.json`), 'utf8')) }));

// GenRank keeps some names apart that mean the same shop or product; those put together by hand count as one here.
for (const c of corners) {
  c.same = {};
  // Only eating places: the groups of the electronics corners are whole product lines, not one product.
  const p = path.join(ROOT, `data/genrank/${c.id}/${c.id}_rivals.json`);
  const groups = fs.existsSync(p) ? JSON.parse(fs.readFileSync(p, 'utf8')).real_groups.map((g) => g.entities) : [];
  for (const g of groups) {
    const ids = g.map((e) => e.entity).filter((id) => c.entities[id]);
    const main = [...ids].sort((a, b) => c.entities[a].name.length - c.entities[b].name.length)[0];
    for (const id of ids) c.same[id] ??= main;
  }
}

/** Names by place for one AI in one week: [[place, [entity id…]]…]. */
function placesOf(c, q, week, ai) {
  const a = c.answers.find((x) => x.question === q && x.week === week && x.ai === ai);
  const by = new Map();
  const seen = new Set();
  for (const p of a?.picks ?? []) {
    const id = c.same[p.entity] ?? p.entity;
    if (seen.has(id)) continue;
    seen.add(id);
    by.set(p.rank, [...(by.get(p.rank) ?? []), id]);
  }
  return [...by].sort((x, y) => x[0] - y[0]);
}
const firstOf = (c, q, week, ai) => { const p = placesOf(c, q, week, ai)[0]; return p?.[0] === 1 ? p[1] : []; };
const nameOf = (c, id) => c.entities[id]?.name ?? '';
const linkOf = (c, id) => `<a href="${safeUrl(c.entities[id]?.genrank_page)}">${esc(nameOf(c, id))}</a>`;

const firstNames = (c, q, week, ai) => firstOf(c, q, week, ai).map((e) => linkOf(c, e)).join(', ');
const pct = (k) => Math.round((k.same / k.pairs) * 100);
const ofShop = (shop) => corners.filter((c) => c.shop === shop);

/** The same AI asked again a week later: how often a first place was still a first place. only: a test on corner, question, AI and the index of the later week; whole: a shared first place must be shared by the same names again. */
function kept(list, only = () => true, whole = false) {
  let pairs = 0;
  let same = 0;
  for (const c of list) {
    const weeks = c.weeks.map((w) => w.week_start);
    for (const q of c.questions) for (const [ai] of AIS) for (let i = 1; i < weeks.length; i++) {
      if (!only(c, q, ai, i)) continue;
      const [x, y] = [firstOf(c, q.slug, weeks[i - 1], ai), firstOf(c, q.slug, weeks[i], ai)];
      if (!x.length || !y.length) continue;
      pairs++;
      if (whole ? x.length === y.length && x.every((e) => y.includes(e)) : x.some((e) => y.includes(e))) same++;
    }
  }
  return { same, pairs };
}

/** One question in one week: did every AI that named a first place name the same one? Needs four AIs or more. */
function agreed(list) {
  let pairs = 0;
  let same = 0;
  for (const c of list) for (const q of c.questions) for (const w of c.weeks) {
    const said = AIS.map(([ai]) => firstOf(c, q.slug, w.week_start, ai)).filter((x) => x.length);
    if (said.length < 4) continue;
    pairs++;
    if (said[0].some((e) => said.every((x) => x.includes(e)))) same++;
  }
  return { same, pairs };
}

/** How often one AI's first place was also a first place of another AI, in the same week and to the same question. */
function company(ai) {
  let pairs = 0;
  let same = 0;
  for (const c of corners) for (const q of c.questions) for (const w of c.weeks) for (const [other] of AIS) {
    const [x, y] = [firstOf(c, q.slug, w.week_start, ai), firstOf(c, q.slug, w.week_start, other)];
    if (other === ai || !x.length || !y.length) continue;
    pairs++;
    if (x.some((e) => y.includes(e))) same++;
  }
  return { same, pairs };
}

/** The electronics answers name single models, one product under several names; those names are not put together here. */
const byPlace = (c) => c.shop !== 'electronics';

/** Every name that was a first place for a question in any week. */
const everFirst = (c, q) => new Set(c.weeks.flatMap((w) => AIS.flatMap(([ai]) => firstOf(c, q.slug, w.week_start, ai))));

/** The AIs whose first place is another one than the week before. */
const changedOf = (c, q) => {
  const [before, now] = c.weeks.slice(-2).map((w) => w.week_start);
  return AIS.filter(([ai]) => {
    const [x, y] = [firstOf(c, q.slug, before, ai), firstOf(c, q.slug, now, ai)];
    return x.length && y.length && !x.some((e) => y.includes(e));
  });
};

/** Three ways to ask again, all counted over the same kinds of shop (those with two questions or more): the same question to the
 * same AI a week later, the same question to another AI, another question about the same kind of shop to the same AI. */
function ladder(list, skip = -1) { // skip: a week whose way of measuring is not comparable with the one before
  const out = { week: { same: 0, pairs: 0 }, ai: { same: 0, pairs: 0 }, words: { same: 0, pairs: 0 } };
  const add = (k, x, y) => { if (x.length && y.length) { out[k].pairs++; if (x.some((e) => y.includes(e))) out[k].same++; } };
  for (const c of list) {
    const weeks = c.weeks.map((w) => w.week_start);
    weeks.forEach((w, i) => c.questions.forEach((q, j) => AIS.forEach(([ai], a) => {
      const x = firstOf(c, q.slug, w, ai);
      if (i && i !== skip) add('week', firstOf(c, q.slug, weeks[i - 1], ai), x);
      for (const [b] of AIS.slice(a + 1)) add('ai', x, firstOf(c, q.slug, w, b));
      for (const other of c.questions.slice(j + 1)) add('words', x, firstOf(c, other.slug, w, ai));
    })));
  }
  return out;
}

/** Where a first place stood a week after it was lost: in second place, third to fifth, lower, or not named at all. */
function fallen(list, skip = -1) {
  const out = { all: 0, second: 0, fifth: 0, lower: 0, gone: 0 };
  for (const c of list) for (const q of c.questions) for (const [ai] of AIS) for (let i = 1; i < c.weeks.length; i++) {
    if (i === skip) continue;
    const [x, y] = [firstOf(c, q.slug, c.weeks[i - 1].week_start, ai), firstOf(c, q.slug, c.weeks[i].week_start, ai)];
    if (!x.length || !y.length || x.some((e) => y.includes(e))) continue;
    const at = Math.min(...placesOf(c, q.slug, c.weeks[i].week_start, ai).filter(([, ids]) => ids.some((e) => x.includes(e))).map(([r]) => r));
    out.all++;
    out[at === 2 ? 'second' : at <= 5 ? 'fifth' : at < Infinity ? 'lower' : 'gone']++;
  }
  return out;
}

const genrankOf = (q, words) => `<a href="${safeUrl(q.genrank_page)}">${words}</a>`;
const bars = (rows, lowUnder) => `<dl>${rows.map(([name, k]) => `<div class="row${pct(k) < lowUnder ? ' low' : ''}"><dt><span>${name} <span class="small">${k.pairs}번 중 ${k.same}번</span></span><b>${pct(k)}%</b></dt><dd><i style="width:${pct(k)}%"></i></dd></div>`).join('')}</dl>`;

/** What to do with it in the game. */
const advice = (k) => (pct(k) >= 65 ? '지난 주차들에는 1위가 대체로 그대로였어요. 1위를 따라가 볼 만해요.'
  : pct(k) >= 50 ? '1위가 절반 넘게 그대로였어요. 1위를 따르되 다른 메뉴도 남겨 두세요.'
    : '1위가 다음 주에 바뀐 일이 더 많았어요. 1위만 믿고 많이 준비하면 남을 수 있어요.');

function page({ file, title, description, image, body, ld }) {
  const up = '../'.repeat(file.split('/').length - 1);
  const url = `${SITE}/${file.replace(/index\.html$/, '')}`;
  write(file, `<!doctype html>
<html lang="ko">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${esc(title)}</title>
<meta name="description" content="${esc(description)}">
<link rel="canonical" href="${url}">
<meta property="og:type" content="website">
<meta property="og:locale" content="ko_KR">
<meta property="og:site_name" content="추천사회">
<meta property="og:title" content="${esc(title)}">
<meta property="og:description" content="${esc(description)}">
<meta property="og:url" content="${url}">
<meta property="og:image" content="${SITE}/${image}">
<meta property="og:image:width" content="1200">
<meta property="og:image:height" content="630">
<meta name="twitter:card" content="summary_large_image">
<meta name="theme-color" content="#5b3a1e">
<link rel="icon" href="${up}img/icon.png">
<link rel="stylesheet" href="${up}style.css">
${ld ? `<script type="application/ld+json">${JSON.stringify(ld).replace(/</g, '\\u003c')}</script>` : ''}
</head>
<body>
${body.replaceAll('{up}', up)}
<footer><div class="wrap">
<p>순위 자료 출처: <a href="https://www.genrank.com/ko-kr">GenRank.com</a>. 같은 질문에 AI가 말한 이름과 순서만 옮겼고, AI가 답한 문장은 싣지 않았어요.</p>
<p>AI의 답은 물을 때마다 달라질 수 있어요. 게임 속 가게와 상품 이름은 모두 지어낸 것이에요.</p>
<p>만든 곳: Studio QwapQwap. 글꼴: Galmuri (SIL OFL 1.1)</p>
</div></footer>
</body>
</html>
`);
  return url;
}

fs.mkdirSync(OUT, { recursive: true });
for (const f of fs.readdirSync(OUT)) fs.rmSync(path.join(OUT, f), { recursive: true, force: true });
fs.cpSync(path.join(ROOT, 'site'), OUT, { recursive: true });
const urls = [];
const weekList = corners[0].weeks.map((w) => w.week_start);
const week = weekList.at(-1);
const nextWeek = new Date(Date.parse(week) + 7 * 86400000).toISOString().slice(0, 10);
const span = `${dayOf(weekList[0])}~${dayOf(week)} 주차`;
const KEEP = [['치킨', ['chicken']], ['피자', ['pizza']], ['햄버거', ['burger']], ['떡볶이', ['tteokbokki']], ['카페', ['cafe']], ['빵집', ['bakery']], ['미용실', ['hair']], ['헬스장', ['gym']], ['이어폰과 헤드폰', ['audio']]]
  .map(([n, ids]) => { const list = corners.filter((c) => ids.includes(c.id)); return { n, list, shop: list[0].shop, k: kept(list) }; }).sort((x, y) => pct(y.k) - pct(x.k));
const [most, least] = [KEEP[0], KEEP.at(-1)];
const several = corners.filter((c) => byPlace(c) && c.questions.length > 1);
const again = ladder(several);
const fall = fallen(corners.filter(byPlace));
const goneShare = Math.round((fall.gone / fall.all) * 100);
console.log('다시 물으면', JSON.stringify(again), '밀려난 1위', JSON.stringify(fall));
console.log('1위 유지', KEEP.map((r) => `${r.n} ${r.k.same}/${r.k.pairs} (엄격 ${pct(kept(r.list, undefined, true))}%)`).join(', '));
const lasting = `${most.n} 1위는 ${pct(most.k)}%가 남고, ${least.n} 1위는 ${pct(least.k)}%만 남아요`;

// said only while the counts still say it
const headline = pct(again.words) < pct(again.ai) && pct(again.ai) < pct(again.week) ? 'AI를 바꿔 묻는 것보다, 질문을 바꿀 때 1위가 더 자주 바뀌어요' : lasting;
const LADDER = [['같은 AI에게 일주일 뒤 다시', again.week], ['같은 질문을 다른 AI에게', again.ai], ['같은 AI에게 질문만 바꿔서', again.words]];

/** The name most AIs put first in a week. */
function mostFirst(c, q, w) {
  const n = new Map();
  for (const [ai] of AIS) for (const e of firstOf(c, q, w, ai)) n.set(e, (n.get(e) ?? 0) + 1);
  return [...n].sort((x, y) => y[1] - x[1])[0];
}

/** What the six AIs put first this week, each name leading to its page on GenRank.com. */
const firsts = (c, q) => `<ul class="firsts">${AIS.map(([ai, name]) => `<li><span>${name}</span><b>${firstNames(c, q.slug, week, ai) || '1위를 말하지 않음'}</b></li>`).join('')}</ul>
<p class="small">${dayOf(week)} 주차. 출처: ${genrankOf(q, 'GenRank.com의 이 질문 페이지')}</p>`;
const tabsFor = (t, p, words) => `<div class="tabs" role="tablist" aria-label="${words}">${SHOPS.map(([id, n], i) => `<button type="button" role="tab" id="${t}-${id}" aria-controls="${p}-${id}" aria-selected="${i === 0}">${n.replace(/^(화덕|수제|골목|동네) /, '')}</button>`).join('')}</div>`;
const playOf = (shop, words) => `<a class="btn go" href="{up}play/?shop=${shop}">${words}</a>`;

/** The street's news for one corner: what moved since last week, and what four weeks of answers have in common. Names and places only; no reasons. */
const SPAN = 4;
function streetNews(c) {
  const weeks = weekList.slice(-SPAN);
  const top3 = (w, q, ai) => placesOf(c, q, w, ai).filter(([r]) => r <= 3).flatMap(([, ids]) => ids);
  const said = (w, ais = AIS) => ais.flatMap(([ai]) => c.questions.map((q) => top3(w, q.slug, ai))).filter((x) => x.length);
  const count = (lists, id) => lists.filter((l) => l.includes(id)).length;
  const [before, now] = [said(weeks.at(-2)), said(weeks.at(-1))];
  const late = weeks.flatMap((w) => said(w));
  const ids = [...new Set(late.flat())];
  const moves = ids.map((id) => ({ id, was: count(before, id), is: count(now, id) }));
  const firstMoves = c.questions.flatMap((q) => changedOf(c, q).map(([ai, n]) => ({ q, ai, n })));
  const compared = c.questions.reduce((n, q) => n + AIS.filter(([ai]) => firstOf(c, q.slug, weeks.at(-2), ai).length && firstOf(c, q.slug, weeks.at(-1), ai).length).length, 0);
  const steady = ids.map((id) => ({ id, n: count(late, id) })).sort((x, y) => y.n - x.n).slice(0, 3);
  const taste = AIS.map(([ai, n]) => {
    const mine = weeks.flatMap((w) => said(w, [[ai]]));
    const rest = weeks.flatMap((w) => said(w, AIS.filter(([a]) => a !== ai)));
    const best = ids.map((id) => ({ id, a: count(mine, id), b: count(rest, id) })).filter((x) => x.a >= 2).sort((x, y) => (y.a / mine.length - y.b / rest.length) - (x.a / mine.length - x.b / rest.length))[0];
    return best && best.a / mine.length > best.b / rest.length ? { n, ...best, mine: mine.length, rest: rest.length } : null;
  }).filter(Boolean);
  return { c, weeks, firstMoves, compared, late: late.length, before: before.length, now: now.length, steady, taste,
    up: moves.filter((m) => m.is > m.was).sort((x, y) => (y.is - y.was) - (x.is - x.was)).slice(0, 3),
    down: moves.filter((m) => m.is < m.was).sort((x, y) => (y.was - y.is) - (x.was - x.is)).slice(0, 3) };
}
const planOf = (shop, words = '이 순위로 가게 열기') => `<a class="btn go" href="{up}play/?shop=${shop}&amp;start=news">${words}</a>`;
const versionOf = (w) => corners[0].weeks.find((x) => x.week_start === w).methodology_version;
const major = (w) => Number.parseInt(versionOf(w), 10);

/** full: with the table of every AI's own taste. */
function paper(n, full) {
  const { c, weeks } = n;
  const move = (m) => `<li><b>${linkOf(c, m.id)}</b> <span>${m.was}개 → ${m.is}개</span></li>`;
  const none = (t) => `<li>${t}</li>`;
  const broke = weeks.some((w, i) => i && major(w) !== major(weeks[i - 1]));
  const t = [...n.taste].sort((x, y) => (y.a / y.mine - y.b / y.rest) - (x.a / x.mine - x.b / x.rest))[0];
  const tasteLine = (x) => `${n.taste.length ? `${x.n}의 답 ${x.mine}개 중 ${x.a}개, 다른 AI들의 답 ${x.rest}개 중 ${x.b}개` : ''}`;
  return `<div class="paper">
<p class="dateline"><b>${c.name} 상권 소식</b><span>${dayOf(week)} 주차</span></p>
<div class="story lead-story"><h3>지난주와 1위가 달라진 답 ${n.compared}개 중 ${n.firstMoves.length}개</h3>
${n.firstMoves.length ? `<ul>${n.firstMoves.slice(0, 3).map(({ q, ai, n: name }) => `<li>${name}: ${firstNames(c, q.slug, weeks.at(-2), ai)} → <b>${firstNames(c, q.slug, week, ai)}</b></li>`).join('')}</ul>` : '<p>여섯 AI의 1위가 지난주 그대로예요.</p>'}</div>
<div class="story"><h3>오른 이름</h3><ul>${n.up.map(move).join('') || none('3위 안에 더 꼽힌 이름은 없어요.')}</ul></div>
<div class="story"><h3>내린 이름</h3><ul>${n.down.map(move).join('') || none('3위 안에서 줄어든 이름은 없어요.')}</ul></div>
<div class="story"><h3>최근 ${weeks.length}주 꾸준한 이름</h3><ul>${n.steady.map((x) => `<li><b>${linkOf(c, x.id)}</b> <span>답 ${n.late}개 중 ${x.n}개</span></li>`).join('')}</ul></div>
<div class="story"><h3>AI마다 다른 취향</h3>${full && n.taste.length ? `<ul>${n.taste.map((x) => `<li><b>${linkOf(c, x.id)}</b> <span>${tasteLine(x)}</span></li>`).join('')}</ul>` : t ? `<p><b>${linkOf(c, t.id)}</b> ${tasteLine(t)}에서 3위 안이었어요.</p>` : '<p>한 AI만 유난히 꼽은 이름은 없어요.</p>'}</div>
<p class="small">숫자는 3위 안에 꼽은 답의 수예요 (지난주 답 ${n.before}개, 이번 주 답 ${n.now}개). ${broke ? '이 사이에 GenRank.com의 측정 방식이 크게 바뀌어서, 달라진 까닭이 측정 방식일 수도 있어요. ' : ''}${c.shop === 'electronics' ? '제품은 모델마다 따로 셌어요. ' : ''}왜 바뀌었는지는 이 자료로 알 수 없어요. 근거: ${c.questions.map((q) => genrankOf(q, `“${esc(q.text)}”`)).join(', ')}</p>
<div class="btns">${planOf(c.shop)}${full ? '' : `<a class="btn" href="{up}shop/${c.shop}/#news">소식 더 보기</a>`}</div></div>`;
}

/** The questions whose first places moved most since last week. */
const moved = corners.flatMap((c) => c.questions.map((q) => ({ c, q, who: changedOf(c, q) }))).filter((x) => x.who.length).sort((x, y) => y.who.length - x.who.length);
const allQuestions = corners.reduce((n, c) => n + c.questions.length, 0);

// a day at the bakery on the front page: the game's numbers, this week's answers
const gameFile = (f) => JSON.parse(fs.readFileSync(path.join(ROOT, `godot/data/${f}.json`), 'utf8'));
const [bake, heard] = [gameFile('diner_bakery'), gameFile('genrank_bakery')];
const trial = (() => {
  const part = (list, id) => bake[list].find((x) => x.id === id);
  const places = bake.rivals.slice(0, heard.groups.length).map((x) => ({ id: x.id, name: x.name_ko, flavor: x.flavor }));
  const breads = bake.menu.map((m) => {
    const made = [part('doughs', m.dough), part('fillings', m.filling)];
    const taste = Object.fromEntries(Object.keys(bake.axes).map((a) => [a, Math.min(3, made.reduce((n, x) => n + (x.taste[a] ?? 0), 0))]));
    return { id: m.id, name: m.name_ko, price: m.price, cost: made.reduce((n, x) => n + x.cost, 0),
      place: bake.rivals.find((x) => Object.entries(x.match).every(([k, v]) => m[k] === v)).id,
      suits: Object.fromEntries(Object.entries(bake.types).map(([t, { like }]) => [t, Math.max(0, 100 - 10 * Object.keys(like).reduce((n, a) => n + Math.abs(like[a] - taste[a]), 0))])) };
  });
  const last = heard.weeks.at(-1);
  const all = Object.values(last.weights).reduce((a, b) => a + b, 0);
  const ids = { naver_ai_tab: 'naver_aitab', google_overview: 'google_aio' };
  return { week: last.week_start, teams: bake.day.teams, tray: bake.tray, room: 8, start: bake.start.dough, breads, places, pick: bake.pick_chance,
    asks: bake.buy.asks, givesUp: bake.buy.gives_up, enough: bake.buy.enough, same: bake.buy.same, gift: bake.buy.gift, types: Object.keys(bake.types),
    reasons: bake.purposes.filter((x) => x.question).map((x) => ({ id: x.id, question: x.question, buys: x.buys, chance: x.chance_by_time })),
    ais: AIS.map(([id, name]) => ({ id: ids[id] ?? id, name, share: last.weights[ids[id] ?? id] / all })),
    answers: Object.fromEntries(heard.questions.map((q) => [q.slug, Object.fromEntries(Object.entries(heard.answers[q.slug][last.week_start]).map(([ai, said]) => [ai, said.map(([who, rank]) => [places[heard.groups.findIndex((g) => g.includes(who))]?.id ?? '', rank])]))])) };
})();
/** How many of the six AIs named a made-up place among their first five. */
const namedBy = (slug, place) => Object.values(trial.answers[slug]).filter((said) => said.some(([id, rank]) => id === place && rank <= 5)).length;
const bakery = ofShop('bakery')[0];
const trialHtml = `<div class="trial" id="try">
<h2>빵집 사장으로 하루만</h2>
<p>내일 구울 빵을 정하세요. ${dayOf(trial.week)} 주차에 AI들이 실제로 한 답을 듣고 손님 ${trial.teams}팀이 와요.</p>
<table class="heard"><thead><tr><th scope="col">AI 여섯 곳 중 5위 안에 꼽은 곳</th>${trial.reasons.map((x) => `<th scope="col"><a href="q/${x.question}/">${x.id === 'pilgrim' ? '빵지순례 손님' : '동네 손님'}</a></th>`).join('')}<th scope="col">구울 양</th></tr></thead><tbody>${trial.breads.map((b) => { const at = trial.places.find((x) => x.id === b.place); return `<tr data-bread="${b.id}"><th scope="row"><img src="img/bread-${b.id}.png" width="45" height="27" alt=""><span><b>${b.name}</b><br>${at.name} 맛</span></th>${trial.reasons.map((x) => `<td>${namedBy(x.question, b.place)}곳</td>`).join('')}<td class="set"><button type="button" class="less" aria-label="${b.name} 한 판 줄이기">−</button><output>${trial.start[b.id]}판</output><button type="button" class="more" aria-label="${b.name} 한 판 늘리기">+</button></td></tr>`; }).join('')}</tbody></table>
<p class="bakebar"><button type="button" class="btn go bake">문 열기</button><span class="small">한 판에 ${trial.tray}개, 모두 ${trial.room}판까지. <span class="best"></span></span></p>
<div class="outcome" aria-live="polite">${resultOf(trial, runDay(trial, trial.start))}</div>
<p class="small">손님이 AI 답을 듣고 빵을 고르는 계산은 게임과 같아요. 굽기, 진열, 계산 줄은 뺐어요. 빵집 이름과 맛은 지어낸 것이고, 순서만 ${heard.questions.map((q, i) => genrankOf(bakery.questions.find((x) => x.slug === q.slug), `GenRank.com의 실제 답${i ? ' (빵지순례)' : ''}`)).join(', ')}을 따라요.</p>
<div class="btns">${playOf('bakery', '게임에서 빵집 열기')}</div>
<script type="application/json">${JSON.stringify(trial).replace(/</g, '\\u003c')}</script>
<noscript><p class="small">빵을 바꿔 보려면 자바스크립트가 필요해요. 위 결과는 세 가지를 두 판씩 구웠을 때예요.</p></noscript>
</div>
<script type="module">
import('./trial.js').then((t) => t.open(document.getElementById('try'))).catch(() => {
  const p = document.createElement('p');
  p.textContent = '체험을 불러오지 못했어요. 인터넷 연결을 확인하고 새로고침해 주세요. 게임은 바로 열 수 있어요.';
  document.querySelector('#try .bakebar').replaceWith(p);
});
</script>`;

// the front page
urls.push(page({
  file: 'index.html', image: 'og/index.png',
  title: '추천사회: AI가 추천한 가게로 손님이 몰리는 거리',
  description: 'AI가 추천한 가게로 손님이 몰리는 거리에서 내 가게를 꾸리는 도트 경영 게임. GenRank.com의 실제 주간 순위가 손님을 움직입니다. 설치 없이 브라우저에서 바로 시작해요.',
  ld: { '@context': 'https://schema.org', '@type': 'VideoGame', name: '추천사회', url: `${SITE}/`, inLanguage: 'ko', genre: '경영 시뮬레이션', gamePlatform: 'Web browser', applicationCategory: 'Game', operatingSystem: 'Any', author: { '@type': 'Organization', name: 'Studio QwapQwap' }, offers: { '@type': 'Offer', price: 0, priceCurrency: 'KRW' } },
  body: `<header class="street"><div class="wrap">
<div class="words"><h1 class="sign">추천사회</h1>
<p class="lead">AI가 추천한 가게로 손님이 몰리는 거리에서, 내 가게를 꾸리는 게임</p>
<p>오늘 저녁 맛집을 AI에게 물어보셨나요? 그 답이 가게 사장에게는 어떤 하루가 되는지, 퇴근길 10분 동안 겪어 보세요. 설치와 가입 없이 컴퓨터와 휴대폰에서 바로 시작해요.</p>
<div class="btns"><a class="btn go" href="play/">바로 가게 열기</a></div>
<img class="shot" src="img/shop-pizza.png" width="1280" height="720" alt="게임 화면. 화덕 피자집에 손님들이 앉아 있고 사장이 피자를 굽고 있다.">
<nav class="ways" aria-label="더 보기"><a href="shop/">가게 ${SHOPS.length}곳 모두 보기</a><a href="q/">AI에게 한 질문 ${allQuestions}개와 답</a><a href="facts/">${weekList.length}주 동안 찾은 사실</a></nav></div>
${trialHtml}
</div></header>
<div class="awning"></div>
<main>
<section class="shops"><div class="wrap"><h2>가게마다 하는 일이 달라요</h2>
<div class="row">${SHOPS.map(([id, n, text]) => `<article class="shop"><img src="img/shop-${id}.png" width="1280" height="720" loading="lazy" alt="${n} 게임 화면"><div><h3>${n}</h3><p>${text}</p><p><a class="open" href="play/?shop=${id}">${n} 열기</a> <a href="shop/${id}/">이번 주 순위</a></p></div></article>`).join('\n')}</div>
</div></section>
<section class="news tabbed" id="news"><div class="wrap"><h2>이번 주 AI 상권 소식</h2>
<p style="margin-top:12px">여섯 AI의 실제 답을 지난주, 최근 ${SPAN}주와 견주어 세었어요. 새 소식은 매주 일요일에 확인하고, 다음은 ${dayOf(nextWeek)} 주차예요.</p>
${tabsFor('n', 'np', '상권 고르기')}
${SHOPS.map(([id]) => `<div role="tabpanel" id="np-${id}" aria-labelledby="n-${id}">${paper(streetNews(ofShop(id)[0]), false)}</div>`).join('\n')}
<p class="small" style="margin-top:16px">질문 ${allQuestions}개 가운데 ${moved.length}개에서 1위를 바꾼 AI가 나왔어요. 단추를 누르면 이 주차의 순위로 가게를 열어요. 다음 주차가 나올 때까지 이 순위로 장사해요. 게임 속 이름은 모두 지어낸 것이에요.</p>
</div></section>
<section class="keeps" id="facts"><div class="wrap">
<div><p class="small">${weekList.length}주 동안 모은 답을 세어 찾은 사실</p>
<h2>${headline}</h2>
<p style="margin-top:16px">카페, 빵집, 미용실, 헬스장처럼 질문이 둘 이상인 업종에서 1위가 그대로였던 비율이에요. 예를 들어 “빵 맛있는 베이커리 프랜차이즈”와 “빵지순례 빵집”은 같은 AI에게 물어도 1위가 달라요.</p>
<p><b>1위에서 밀려난 이름 ${fall.all}번 중 ${fall.gone}번(${goneShare}%)은 다음 주 답에서 아예 사라졌어요.</b> 2위로 내려간 건 ${fall.second}번이에요.</p>
<p>그래서 게임에서도 손님마다 다른 질문을 하고 와요. 왜 바뀌었는지는 이 자료로 알 수 없어요.</p>
<div class="btns"><a class="btn go" href="facts/">근거와 세는 방법 보기</a></div></div>
<div class="receipt">${bars(LADDER, 0)}
<p class="small" style="margin:16px 0 0">AI 여섯 곳, 질문 ${several.reduce((n, c) => n + c.questions.length, 0)}개, ${span}. 공동 1위는 하나라도 겹치면 같다고 셌어요. 출처: ${several.map((c) => genrankOf(c.questions[0], `GenRank.com ${c.name} 질문`)).join(', ')}</p></div>
</div></section>
<section class="phones"><div class="wrap"><div><h2>휴대폰에서는 한 손으로</h2>
<p style="margin-top:16px">세로 화면에 맞춰 단추가 아래로 내려와요. 손가락으로 바닥을 누르면 사장님이 걸어가고, 할 일은 큰 단추로 나와요.</p></div>
${[['phone-ask', '손님이 AI에게 추천받은 맛을 찾고, 비슷한 메뉴를 골라 권하는 휴대폰 화면'], ['phone-fry', '치킨을 튀기는 휴대폰 화면. 할 일 단추가 아래에 있다'], ['phone', '네 사람 입맛에 맞춰 피자를 나누는 휴대폰 화면']].map(([f, alt]) => `<img src="img/${f}.png" width="390" height="844" loading="lazy" alt="${alt}">`).join('')}
</div></section>
<section id="week"><div class="wrap"><h2>손님이 AI에게 하는 질문 ${allQuestions}개</h2>
<p style="margin-top:12px">질문마다 여섯 AI의 이번 주 답과 ${weekList.length}주 동안의 1위를 한 페이지에 모았어요.</p>
<div class="asks">${corners.map((c) => `<div><h3>${c.name}</h3><ul>${c.questions.map((q) => `<li><a href="q/${q.slug}/">${esc(q.text)}</a></li>`).join('')}</ul></div>`).join('')}</div>
</div></section>
</main>
<script>
(() => {
  // the groups of tabs on the page follow each other: one shop is looked at everywhere
  const groups = [...document.querySelectorAll('.tabbed')].map((g) => [...g.querySelectorAll('[role=tab]')]);
  const show = (at) => groups.forEach((tabs) => tabs.forEach((t, i) => {
    t.setAttribute('aria-selected', i === at);
    t.tabIndex = i === at ? 0 : -1;
    document.getElementById(t.getAttribute('aria-controls')).hidden = i !== at;
  }));
  groups.forEach((tabs) => tabs.forEach((t, i) => {
    t.onclick = () => show(i);
    t.onkeydown = (e) => {
      const by = { ArrowRight: 1, ArrowLeft: -1 }[e.key];
      if (!by) return;
      const to = (i + by + tabs.length) % tabs.length;
      show(to);
      tabs[to].focus();
    };
  }));
  document.querySelectorAll('.tabbed').forEach((g) => g.classList.add('on'));
  show(0);
})();
</script>`,
}));

// what ten weeks of answers show, with every number it was counted from
const jump = corners[0].weeks.findIndex((w, i, all) => i && Math.abs(Number.parseInt(w.methodology_version, 10) - Number.parseInt(all[i - 1].methodology_version, 10)) > 0);
const calm = (list) => kept(list, (c, q, ai, i) => i !== jump);
const perAi = AIS.map(([ai, n]) => ({ n, k: kept(corners, (c, q, a) => a === ai), with: company(ai) }));
const alone = [...perAi].sort((x, y) => pct(x.with) - pct(y.with))[0];
const steady = [...perAi].sort((x, y) => pct(y.k) - pct(x.k));
const perQuestion = corners.flatMap((c) => c.questions.map((q) => ({ c, q, names: everFirst(c, q).size, k: kept([c], (_, x) => x.slug === q.slug) })));
const wild = perQuestion.filter((x) => byPlace(x.c)).sort((x, y) => y.names - x.names);
const [apart] = corners.filter((c) => byPlace(c) && c.questions.length > 1).map((c) => ({ c, k: agreed([c]) })).sort((x, y) => x.k.same / x.k.pairs - y.k.same / y.k.pairs);
const strict = (list) => kept(list, undefined, true);
urls.push(page({
  file: 'facts/index.html', image: 'og/facts.png',
  title: `${headline} | 추천사회`,
  description: `질문만 바꿨을 때 같은 1위 ${pct(again.words)}%, AI만 바꿨을 때 ${pct(again.ai)}%, 일주일 뒤 다시 물었을 때 ${pct(again.week)}%. 질문 ${allQuestions}개, AI 여섯 곳, ${span}. 출처 GenRank.com`,
  ld: { '@context': 'https://schema.org', '@type': 'Dataset', name: 'AI가 꼽은 1위가 다음 주에도 1위인 비율', description: `질문 ${allQuestions}개에 여섯 AI가 답한 1위를 주마다 견준 횟수`, temporalCoverage: `${weekList[0]}/${week}`, inLanguage: 'ko', isBasedOn: 'https://www.genrank.com/ko-kr', creator: { '@type': 'Organization', name: 'Studio QwapQwap' } },
  body: `<div class="awning"></div><main class="q wrap">
<nav class="crumb"><a href="{up}">추천사회</a><a href="{up}q/">질문 모두 보기</a></nav>
<h1>${headline}</h1>
<p style="margin-top:20px">${span}, AI 여섯 곳, 질문 ${allQuestions}개의 답을 주마다 견주어 찾았어요. 아래 숫자는 모두 센 횟수와 함께 적었고, 질문마다 GenRank.com의 원래 자료로 갈 수 있어요.</p>
<h2>1. 질문을 바꾸면 1위가 가장 자주 바뀌어요</h2>
<div class="receipt">${bars(LADDER, 0)}</div>
<p style="margin-top:28px">질문이 둘 이상인 업종(${several.map((c) => c.name).join(', ')})만 모아 세 가지를 같은 자료에서 세었어요. 질문이 다르면 묻는 것도 조금씩 다르니 1위가 달라지는 건 자연스러워요. 다만 어느 AI에게 묻느냐보다 무엇을 어떻게 묻느냐에 따라 더 크게 달라졌어요.${jump > 0 ? ` GenRank.com의 측정 방식이 크게 바뀐 ${dayOf(weekList[jump])} 주차를 빼면 일주일 뒤 다시 물었을 때는 ${pct(ladder(several, jump).week)}%예요. 나머지 둘은 같은 주끼리 견준 값이라 바뀌지 않아요.` : ''}</p>
<div class="scroll"><table><thead><tr><th scope="col">업종</th><th scope="col">일주일 뒤 다시</th><th scope="col">다른 AI에게</th><th scope="col">질문만 바꿔서</th></tr></thead><tbody>${several.map((c) => { const l = ladder([c]); return `<tr><th scope="row">${c.name}</th>${['week', 'ai', 'words'].map((k) => `<td>${pct(l[k])}% (${l[k].pairs}번 중 ${l[k].same}번)</td>`).join('')}</tr>`; }).join('')}</tbody></table></div>
<h2>2. 밀려난 1위 ${fall.all}번 중 ${fall.gone}번은 목록에서 사라졌어요</h2>
<p>1위가 바뀐 다음 주에 예전 1위가 어디에 있는지 찾아보았어요. 전자기기를 뺀 가게 질문만 세었고, AI가 말하는 이름의 수는 주마다 달라요.${jump > 0 ? ` 측정 방식이 바뀐 주를 빼면 ${fallen(corners.filter(byPlace), jump).all}번 중 ${fallen(corners.filter(byPlace), jump).gone}번이에요.` : ''}</p>
<div class="receipt">${bars([['답에서 사라짐', 'gone'], ['2위', 'second'], ['3위에서 5위', 'fifth'], ['6위 아래', 'lower']].map(([t, k]) => [t, { same: fall[k], pairs: fall.all }]), 0)}</div>
<h2>3. 업종마다 1위가 다음 주에도 1위인 비율이 달라요</h2>
<div class="receipt">${bars(KEEP.map((r) => [`<a href="{up}shop/${r.shop}/">${r.n}</a> <span class="small">질문 ${r.list[0].questions.length}개,</span>`, r.k]), 50)}</div>
<p style="margin-top:28px">${most.n}과 ${least.n} 사이의 차이가 가장 커요. ${jump > 0 ? `GenRank.com의 측정 방식이 크게 바뀐 ${dayOf(weekList[jump])} 주차를 빼고 세어도 ${most.n} ${pct(calm(most.list))}%, ${least.n} ${pct(calm(least.list))}%예요.` : ''}</p>
<div class="btns"><a class="btn go" href="{up}play/?shop=${least.shop}">${SHOPS.find((x) => x[0] === least.shop)[1]} 열고 겪어 보기</a><a class="btn" href="{up}play/?shop=electronics&amp;start=1">1위를 몇 개 살지 정해 보기</a></div>
<h2>4. ${apart.c.name}: AI들의 1위가 모두 같았던 적은 ${apart.k.pairs}번 중 ${apart.k.same}번</h2>
<p>질문 ${apart.c.questions.length}개를 ${weekList.length}주 동안 물었어요. 어떤 AI에게 물었는지에 따라 손님이 찾는 곳이 달라져요. 이번 주 “${esc(apart.c.questions[0].text)}”의 답이 이랬어요.</p>
${firsts(apart.c, apart.c.questions[0])}
<div class="btns"><a class="btn go" href="{up}play/?shop=${apart.c.shop}">${SHOPS.find((x) => x[0] === apart.c.shop)[1]} 열고 겪어 보기</a></div>
<h2>5. 1위를 가장 오래 지킨 AI는 ${steady[0].n}, 다른 AI와 가장 다르게 답한 AI는 ${alone.n}</h2>
<div class="scroll"><table><thead><tr><th scope="col">AI</th><th scope="col">다음 주에도 같은 1위</th><th scope="col">같은 주에 다른 AI와 같은 1위</th></tr></thead><tbody>${steady.map((x) => `<tr><th scope="row">${x.n}</th><td>${pct(x.k)}% (${x.k.pairs}번 중 ${x.k.same}번)</td><td>${pct(x.with)}% (${x.with.pairs}번 중 ${x.with.same}번)</td></tr>`).join('')}</tbody></table></div>
<p>게임에서는 손님마다 쓰는 AI가 달라요. 그래서 같은 날에도 손님마다 찾는 것이 달라요.</p>
<h2>6. ${weekList.length}주 동안 1위 자리에 가장 많은 이름이 오른 가게 질문</h2>
<div class="scroll"><table><thead><tr><th scope="col">질문</th><th scope="col">1위였던 이름</th><th scope="col">다음 주에도 1위</th><th scope="col">출처</th></tr></thead><tbody>${wild.slice(0, 5).map((x) => `<tr><th scope="row"><a href="{up}q/${x.q.slug}/">${esc(x.q.text)}</a></th><td>${x.names}개</td><td>${pct(x.k)}%</td><td>${genrankOf(x.q, 'GenRank.com')}</td></tr>`).join('')}</tbody></table></div>
<h2 id="questions">질문 ${allQuestions}개를 센 결과</h2>
<div class="scroll"><table><thead><tr><th scope="col">질문</th><th scope="col">가게</th><th scope="col">다음 주에도 1위</th><th scope="col">1위였던 이름</th><th scope="col">출처</th></tr></thead><tbody>${perQuestion.map((x) => `<tr><th scope="row"><a href="{up}q/${x.q.slug}/">${esc(x.q.text)}</a></th><td>${x.c.name}</td><td>${x.k.pairs}번 중 ${x.k.same}번</td><td>${x.names}개</td><td>${genrankOf(x.q, 'GenRank.com')}</td></tr>`).join('')}</tbody></table></div>
<h2>세는 방법과 한계</h2>
<ul class="changes"><li>같은 질문에 같은 AI가 두 주 이어서 1위를 말한 경우만 세었어요. 공동 1위는 하나라도 겹치면 같다고 보았어요. 공동 1위의 이름이 모두 같아야 한다고 더 엄격하게 세면 ${most.n} ${pct(strict(most.list))}%, ${least.n} ${pct(strict(least.list))}%예요.</li>
<li>먹는 가게는 같은 곳을 다르게 부른 이름을 하나로 모았어요. 전자기기는 GenRank.com이 나눈 제품 이름을 그대로 써서, 같은 제품의 다른 모델은 다르게 셌어요. 그래서 전자기기의 비율은 조금 낮게 나올 수 있어요.</li>
<li>치킨, 피자, 햄버거, 떡볶이는 질문이 하나씩이라 횟수가 적어요.</li>
<li>1위가 왜 바뀌었는지는 알 수 없어요. AI가 물을 때마다 다르게 답했거나 AI 모델이 바뀐 것일 수도 있어요.</li></ul>
</main>`,
}));

// one page for every kind of shop
for (const [id, n, text] of SHOPS) {
  const list = ofShop(id);
  const k = kept(list);
  const news = moved.filter((x) => x.c.shop === id);
  const count = list.reduce((m, c) => m + c.questions.length, 0);
  urls.push(page({
    file: `shop/${id}/index.html`, image: `og/shop-${id}.png`,
    title: `${n}: 이번 주 AI 추천 순위와 가게 운영 | 추천사회`,
    description: `${text} ${dayOf(week)} 주차에 AI 여섯 곳이 질문 ${count}개에 답한 1위와, 1위가 다음 주에도 남은 비율 ${pct(k)}%. 출처 GenRank.com`,
    ld: { '@context': 'https://schema.org', '@type': 'WebPage', name: `${n}: 이번 주 AI 추천 순위와 가게 운영`, inLanguage: 'ko', isPartOf: `${SITE}/` },
    body: `<div class="awning"></div><main class="q wrap">
<nav class="crumb"><a href="{up}">추천사회</a>${SHOPS.filter((x) => x[0] !== id).map((x) => `<a href="{up}shop/${x[0]}/">${x[1]}</a>`).join('')}</nav>
<h1>${n}</h1>
<p style="margin-top:16px">${text}</p>
<img class="shot" src="{up}img/shop-${id}.png" width="1280" height="720" alt="${n} 게임 화면">
<div class="btns">${playOf(id, `${n} 열기`)}</div>
<h2>1위가 다음 주에도 남은 비율: ${pct(k)}%</h2>
<p>${k.pairs}번 중 ${k.same}번이에요 (${span}). ${advice(k)} <a href="{up}facts/">어떻게 세었나요?</a></p>
<h2 id="news">이번 주 AI 상권 소식</h2>
${list.map((c) => paper(streetNews(c), true)).join('')}
<h2>이번 주 AI들이 꼽은 1위</h2>
${list.map((c) => `${list.length > 1 ? `<h3>${c.name}</h3>` : ''}${c.questions.map((q) => `<article class="answer"><h3><a href="{up}q/${q.slug}/">${esc(q.text)}</a></h3>${firsts(c, q)}</article>`).join('')}`).join('')}
<h2>지난주와 달라진 질문</h2>
${news.length ? `<ul class="changes">${news.map(({ q, who }) => `<li><a href="{up}q/${q.slug}/">${esc(q.text)}</a>: ${who.map((x) => x[1]).join(', ')}</li>`).join('')}</ul>` : '<p>1위가 바뀐 질문은 없었어요.</p>'}
<div class="btns">${playOf(id, `${n} 열기`)}</div>
</main>`,
  }));
}

// the two lists: every shop, every question
urls.push(page({
  file: 'shop/index.html', image: 'og/play.png', title: '가게 아홉 곳과 사장님이 하는 일 | 추천사회',
  description: `${SHOPS.map((x) => x[1]).join(', ')}. 업종마다 조리와 손님이 다른 도트 경영 게임의 가게 목록과 이번 주 AI 추천 순위.`,
  body: `<div class="awning"></div><main class="q wrap"><nav class="crumb"><a href="{up}">추천사회</a><a href="{up}q/">질문 모두 보기</a></nav><h1>가게 ${SHOPS.length}곳</h1>
${SHOPS.map(([id, n, text]) => `<h2><a href="{up}shop/${id}/">${n}</a></h2><p>${text}</p><p><a href="{up}play/?shop=${id}">${n} 열기</a></p>`).join('\n')}</main>`,
}));
urls.push(page({
  file: 'q/index.html', image: 'og/index.png', title: `AI에게 한 질문 ${allQuestions}개와 이번 주 1위 | 추천사회`,
  description: `${dayOf(week)} 주차에 여섯 AI가 질문 ${allQuestions}개에 1위로 가장 많이 꼽은 이름. 출처 GenRank.com`,
  body: `<div class="awning"></div><main class="q wrap"><nav class="crumb"><a href="{up}">추천사회</a><a href="{up}shop/">가게 모두 보기</a><a href="{up}facts/">찾은 사실</a></nav><h1>손님이 AI에게 하는 질문 ${allQuestions}개</h1>
<p style="margin-top:12px">${dayOf(week)} 주차에 여섯 AI가 1위로 가장 많이 꼽은 이름이에요. 질문을 누르면 AI마다 뭐라고 했는지 볼 수 있어요.</p>
<div class="board">${corners.map((c) => `<h3><a href="{up}shop/${c.shop}/">${c.name}</a></h3><ul>${c.questions.map((q) => { const m = mostFirst(c, q.slug, week); return `<li><a href="{up}q/${q.slug}/">${esc(q.text)}</a><span>${m ? `${linkOf(c, m[0])} (AI ${m[1]}곳)` : '1위를 말한 AI 없음'}</span>${genrankOf(q, 'GenRank.com')}</li>`; }).join('')}</ul>`).join('')}</div></main>`,
}));

// one page for every question
for (const c of corners) for (const q of c.questions) {
  const weeks = c.weeks.map((w) => w.week_start);
  const [now, before] = [weeks.at(-1), weeks.at(-2)];
  const answered = AIS.filter(([ai]) => placesOf(c, q.slug, now, ai).length);
  const rowsNow = AIS.map(([ai, name]) => {
    const places = placesOf(c, q.slug, now, ai).filter(([r]) => r <= 5);
    return `<tr><th scope="row">${name}</th>${places.length ? [1, 2, 3, 4, 5].map((r) => `<td${r === 1 ? ' class="first"' : ''}>${(places.find((p) => p[0] === r)?.[1] ?? []).map((e) => linkOf(c, e)).join('<br>')}</td>`).join('') : '<td colspan="5">이번 주에는 이름을 말하지 않았어요</td>'}</tr>`;
  }).join('');
  const changed = AIS.map(([ai, name]) => {
    const [a, b] = [firstOf(c, q.slug, before, ai), firstOf(c, q.slug, now, ai)];
    if (!a.length || !b.length || a.some((x) => b.includes(x))) return null;
    return `<li>${name}: ${a.map((e) => esc(nameOf(c, e))).join(', ')} → <b>${b.map((e) => esc(nameOf(c, e))).join(', ')}</b></li>`;
  }).filter(Boolean);
  const top = mostFirst(c, q.slug, now);
  const k = kept([c], (_, x) => x.slug === q.slug);
  const shopName = SHOPS.find((s) => s[0] === c.shop)[1];
  urls.push(page({
    file: `q/${q.slug}/index.html`, image: `og/${q.slug}.png`,
    title: `"${q.text}" AI들은 뭐라고 답했을까? (${dayOf(now)} 주차) | 추천사회`,
    description: `${dayOf(now)} 주차에 AI ${answered.length}곳이 "${q.text}"에 답한 이름과 순서.${top ? ` 1위로 가장 많이 나온 이름은 ${nameOf(c, top[0])}.` : ''} 1위가 지난주와 달라진 AI는 ${changed.length}곳. 출처 GenRank.com`,
    ld: { '@context': 'https://schema.org', '@type': 'Dataset', name: `"${q.text}"에 대한 AI별 추천 순위`, description: `여섯 AI가 ${dayOf(weeks[0])}부터 ${dayOf(now)} 주차까지 답한 이름의 순서`, temporalCoverage: `${weeks[0]}/${now}`, inLanguage: 'ko', isBasedOn: q.genrank_page ?? 'https://www.genrank.com/ko-kr', creator: { '@type': 'Organization', name: 'GenRank.com', url: 'https://www.genrank.com' } },
    body: `<div class="awning"></div><main class="q wrap">
<nav class="crumb"><a href="{up}">추천사회</a><a href="{up}shop/${c.shop}/">${shopName}</a><a href="{up}q/">질문 모두 보기</a></nav>
<div class="asked"><img src="{up}img/guest-${c.shop}.png" width="96" height="120" alt=""><div class="bubble"><h1>${esc(q.text)}</h1></div></div>
<p>${dayOf(now)} 주차에 AI ${answered.length}곳이 이렇게 답했어요. 이름을 누르면 GenRank.com의 자세한 자료로 가요. 같은 곳을 다르게 부른 이름은 하나로 모았어요.</p>
<div class="scroll"><table><thead><tr><th scope="col">AI</th>${[1, 2, 3, 4, 5].map((r) => `<th scope="col">${r}위</th>`).join('')}</tr></thead><tbody>${rowsNow}</tbody></table></div>
<p class="small">측정 주: ${dayOf(now)} 주차. 출처: ${genrankOf(q, 'GenRank.com의 이 질문 페이지')}</p>
<h2>1위는 얼마나 남았을까</h2>
<p>다음 주에도 같은 1위였던 건 <b>${k.pairs}번 중 ${k.same}번 (${pct(k)}%)</b>이고, ${weeks.length}주 동안 1위 자리에 오른 이름은 ${everFirst(c, q).size}개예요. ${advice(k)} <a href="{up}facts/">다른 질문과 견주기</a></p>
<h2>지난주와 달라진 1위</h2>
${changed.length ? `<ul class="changes">${changed.join('')}</ul>` : '<p>1위가 바뀐 AI는 없었어요.</p>'}
<h2>주마다 1위였던 이름</h2>
<div class="scroll"><table><thead><tr><th scope="col">주차</th>${AIS.map(([, n]) => `<th scope="col">${n}</th>`).join('')}</tr></thead><tbody>${[...weeks].reverse().map((w) => `<tr><th scope="row">${short(w)}</th>${AIS.map(([ai]) => `<td>${firstOf(c, q.slug, w, ai).map((e) => linkOf(c, e)).join('<br>') || '-'}</td>`).join('')}</tr>`).join('')}</tbody></table></div>
<h2>이 질문을 한 손님이 오는 가게</h2>
<p>게임에서는 이 답을 들은 손님이 가게에 와요. 게임 속 이름은 모두 지어낸 것이고, 순서만 실제 답을 따라요.</p>
<div class="btns"><a class="btn go" href="{up}play/?shop=${c.shop}">${shopName} 열기</a></div>
</main>`,
  }));
}

// an address that does not exist (the same file is shown at any depth, so its links are whole)
page({ file: '404.html', image: 'og/index.png', title: '없는 주소예요 | 추천사회', description: '찾는 페이지가 없어요.', body: `<div class="awning"></div><main class="q wrap"><h1 style="margin-top:40px">여기에는 가게가 없어요</h1><p style="margin-top:16px">주소가 바뀌었거나 잘못 적힌 것 같아요.</p><div class="btns"><a class="btn go" href="${SITE}/play/">가게 열기</a><a class="btn" href="${SITE}/">소개 페이지로</a></div></main>` });
fs.writeFileSync(path.join(OUT, '404.html'), fs.readFileSync(path.join(OUT, '404.html'), 'utf8').replace('<head>', `<head>\n<base href="${SITE}/">\n<meta name="robots" content="noindex">`));

const game = path.join(ROOT, 'dist-godot');
if (fs.existsSync(game)) urls.push(`${SITE}/play/`);
write('sitemap.xml', `<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n${urls.map((u) => `<url><loc>${esc(u)}</loc><lastmod>${corners[0].retrieved}</lastmod></url>`).join('\n')}\n</urlset>\n`);
write('robots.txt', `User-agent: *\nAllow: /\n\nSitemap: ${SITE}/sitemap.xml\n`);

// the game, with the newest answers next to it: it reads them over the ones packed inside
if (fs.existsSync(game)) {
  fs.cpSync(game, path.join(OUT, 'play'), { recursive: true });
  for (const id of [...corners.map((c) => c.id), 'names']) fs.cpSync(path.join(ROOT, `godot/data/genrank_${id}.json`), path.join(OUT, `play/data/genrank_${id}.json`));
  // the exported page does not know where it will stand
  const at = path.join(OUT, 'play/index.html');
  const shell = fs.readFileSync(at, 'utf8');
  const [, name] = shell.match(/<title>([^<]*)/);
  const about = shell.match(/name="description" content="([^"]*)/)?.[1] ?? '';
  const share = [['og:type', 'website'], ['og:locale', 'ko_KR'], ['og:site_name', '추천사회'], ['og:title', name], ['og:description', about], ['og:url', `${SITE}/play/`], ['og:image', `${SITE}/og/play.png`], ['og:image:width', 1200], ['og:image:height', 630]];
  fs.writeFileSync(at, shell.replace('</title>', `</title>\n<link rel="canonical" href="${SITE}/play/">\n${share.map(([p, v]) => `<meta property="${p}" content="${v}">`).join('\n')}\n<meta name="twitter:card" content="summary_large_image">`));
  write('play/data/weeks.json', JSON.stringify({ latest: week, corners: corners.map((c) => c.id) }));
} else console.log('dist-godot이 없어 게임은 넣지 않았습니다.');
console.log(`페이지 ${urls.length}개를 dist-site에 만들었습니다.`);
