/**
 * Builds the public pages around the game: the front page and one page for every question the AIs were asked.
 *
 *   SITE_URL=https://… node scripts/build-site.mjs
 *
 * In:  data/genrank/<corner>/<corner>_weekly.json, site/ (style, fonts, pictures), dist-godot/ (the exported game, if there)
 * Out: dist-site/  (index.html, q/<question>/index.html, play/, sitemap.xml, robots.txt)
 * Only who was named on which place is shown, never the wording of an answer.
 */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const OUT = path.join(ROOT, 'dist-site');
const SITE = (process.env.SITE_URL ?? 'http://127.0.0.1:8792').replace(/\/$/, '');
if (!process.env.SITE_URL) console.log(`SITE_URL이 없어 ${SITE} 로 만듭니다. 공개할 때는 실제 주소를 넣어야 합니다.`);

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
  ['hair', '동네 미용실', '아침에 예약표를 짜고, 손님에게 두 가지를 물어보고, 약이 스며드는 동안 옆 손님 머리를 잘라요.'],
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

/** The same AI asked again a week later: how often a first place was still a first place. */
function kept(ids) {
  let pairs = 0;
  let same = 0;
  for (const c of corners.filter((x) => ids.includes(x.id))) {
    const weeks = c.weeks.map((w) => w.week_start);
    for (const q of c.questions) for (const [ai] of AIS) for (let i = 1; i < weeks.length; i++) {
      const [a, b] = [firstOf(c, q.slug, weeks[i - 1], ai), firstOf(c, q.slug, weeks[i], ai)];
      if (!a.length || !b.length) continue;
      pairs++;
      if (a.some((x) => b.includes(x))) same++;
    }
  }
  return { same, pairs, rate: Math.round((same / pairs) * 100) };
}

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

// the front page
fs.mkdirSync(OUT, { recursive: true });
for (const f of fs.readdirSync(OUT)) fs.rmSync(path.join(OUT, f), { recursive: true, force: true });
fs.cpSync(path.join(ROOT, 'site'), OUT, { recursive: true });
const urls = [];
const week = corners[0].weeks.at(-1).week_start;
const weekFirst = corners[0].weeks[0].week_start;
const rows = [['치킨', ['chicken']], ['피자', ['pizza']], ['햄버거', ['burger']], ['떡볶이', ['tteokbokki']], ['카페', ['cafe']], ['빵집', ['bakery']], ['미용실', ['hair']], ['헬스장', ['gym']], ['이어폰과 헤드폰', ['audio']]].map(([n, ids]) => [n, kept(ids)]).sort((a, b) => b[1].rate - a[1].rate);
console.log('1위 유지', JSON.stringify(rows));

/** The name most AIs put first this week. */
function mostFirst(c, q, w) {
  const n = new Map();
  for (const [ai] of AIS) for (const e of firstOf(c, q, w, ai)) n.set(e, (n.get(e) ?? 0) + 1);
  return [...n].sort((a, b) => b[1] - a[1])[0];
}

urls.push(page({
  file: 'index.html', image: 'og/index.png',
  title: '추천사회: AI가 추천한 가게로 손님이 몰리는 거리',
  description: 'AI가 추천한 가게로 손님이 몰리는 거리에서 내 가게를 꾸리는 도트 경영 게임. GenRank.com의 실제 주간 순위가 손님을 움직입니다. 설치 없이 브라우저에서 바로 시작해요.',
  ld: { '@context': 'https://schema.org', '@type': 'VideoGame', name: '추천사회', url: `${SITE}/`, inLanguage: 'ko', genre: '경영 시뮬레이션', gamePlatform: 'Web browser', applicationCategory: 'Game', operatingSystem: 'Any', author: { '@type': 'Organization', name: 'Studio QwapQwap' }, offers: { '@type': 'Offer', price: 0, priceCurrency: 'KRW' } },
  body: `<header class="street"><div class="wrap">
<div class="words"><h1 class="sign">추천사회</h1>
<p class="lead">AI가 추천한 가게로 손님이 몰리는 거리에서, 내 가게를 꾸리는 게임</p>
<p>내 가게를 한번 차려 보고 싶었던 사람이 쉬는 시간에 하루씩 여는 게임이에요.</p>
<div class="btns"><a class="btn go" href="play/">가게 열기</a><a class="btn" href="#week">이번 주 순위 보기</a></div>
<p class="small">설치와 가입 없이 브라우저에서 바로 시작</p></div>
<img class="shot" src="img/shop-pizza.png" width="1280" height="720" alt="게임 화면. 화덕 피자집에 손님들이 앉아 있고 사장이 피자를 굽고 있다.">
</div></header>
<div class="awning"></div>
<main>
<section class="keeps"><div class="wrap">
<div><h2>AI의 1위는 얼마나 갈까</h2>
<p style="margin-top:16px">같은 AI에게 다음 주에 다시 물었을 때, 1위가 그대로였던 비율이에요.</p>
<p>왜 바뀌었는지는 이 자료로 알 수 없어요. AI의 답은 물을 때마다 달라질 수 있어요.</p>
<div class="btns"><a class="btn" href="play/?shop=electronics">순위 보고 발주해 보기</a></div></div>
<div class="receipt"><dl>${rows.map(([n, k]) => `<div class="row${k.rate < 60 ? ' low' : ''}"><dt><span>${n} <span class="small">${k.pairs}번 중 ${k.same}번</span></span><b>${k.rate}%</b></dt><dd><i style="width:${k.rate}%"></i></dd></div>`).join('')}</dl>
<p class="small" style="margin:16px 0 0">출처: <a href="https://www.genrank.com/ko-kr">GenRank.com</a>, ${dayOf(weekFirst)}~${dayOf(week)} 주차</p></div>
</div></section>
<section class="shops"><div class="wrap"><h2>어떤 가게를 열까</h2>
${SHOPS.map(([id, n, text]) => `<article class="shop"><img src="img/shop-${id}.png" width="1280" height="720" loading="lazy" alt="${n} 게임 화면"><div><h3>${n}</h3><p>${text}</p><a href="play/?shop=${id}">${n} 열기</a></div></article>`).join('\n')}
</div></section>
<section id="week"><div class="wrap"><h2>이번 주 AI들의 답</h2>
<p style="margin-top:12px">${dayOf(week)} 주차에 여섯 AI가 1위로 가장 많이 꼽은 이름이에요. 질문을 누르면 AI마다 뭐라고 했는지 볼 수 있어요.</p>
<div class="board">${corners.map((c) => `<h3>${c.name}</h3><ul>${c.questions.map((q) => { const m = mostFirst(c, q.slug, week); return `<li><a href="q/${q.slug}/">${esc(q.text)}</a><span>${m ? `${esc(nameOf(c, m[0]))} (AI ${m[1]}곳)` : '1위를 말한 AI 없음'}</span></li>`; }).join('')}</ul>`).join('')}</div>
</div></section>
</main>`,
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
  const shopName = SHOPS.find((s) => s[0] === c.shop)[1];
  urls.push(page({
    file: `q/${q.slug}/index.html`, image: `og/${q.slug}.png`,
    title: `"${q.text}" AI들은 뭐라고 답했을까? (${dayOf(now)} 주차) | 추천사회`,
    description: `${dayOf(now)} 주차에 AI ${answered.length}곳이 "${q.text}"에 답한 이름과 순서.${top ? ` 1위로 가장 많이 나온 이름은 ${nameOf(c, top[0])}.` : ''} 1위가 지난주와 달라진 AI는 ${changed.length}곳. 출처 GenRank.com`,
    ld: { '@context': 'https://schema.org', '@type': 'Dataset', name: `"${q.text}"에 대한 AI별 추천 순위`, description: `여섯 AI가 ${dayOf(weeks[0])}부터 ${dayOf(now)} 주차까지 답한 이름의 순서`, temporalCoverage: `${weeks[0]}/${now}`, inLanguage: 'ko', isBasedOn: q.genrank_page ?? 'https://www.genrank.com/ko-kr', creator: { '@type': 'Organization', name: 'GenRank.com', url: 'https://www.genrank.com' } },
    body: `<div class="awning"></div><main class="q wrap">
<nav class="crumb"><a href="{up}">추천사회</a><a href="{up}#week">질문 모두 보기</a></nav>
<div class="asked"><img src="{up}img/guest-${c.shop}.png" width="96" height="120" alt=""><div class="bubble"><h1>${esc(q.text)}</h1></div></div>
<p>${dayOf(now)} 주차에 AI ${answered.length}곳이 이렇게 답했어요. 이름을 누르면 GenRank.com의 자세한 자료로 가요. 같은 곳을 다르게 부른 이름은 하나로 모았어요.</p>
<div class="scroll"><table><thead><tr><th scope="col">AI</th>${[1, 2, 3, 4, 5].map((r) => `<th scope="col">${r}위</th>`).join('')}</tr></thead><tbody>${rowsNow}</tbody></table></div>
<p class="small">측정 주: ${dayOf(now)} 주차. 출처: <a href="${safeUrl(q.genrank_page)}">${q.genrank_page ? 'GenRank.com의 이 질문 페이지' : 'GenRank.com'}</a></p>
<h2>지난주와 달라진 1위</h2>
${changed.length ? `<ul class="changes">${changed.join('')}</ul>` : '<p>1위가 바뀐 AI는 없었어요.</p>'}
<h2>주마다 1위였던 이름</h2>
<div class="scroll"><table><thead><tr><th scope="col">주차</th>${AIS.map(([, n]) => `<th scope="col">${n}</th>`).join('')}</tr></thead><tbody>${[...weeks].reverse().map((w) => `<tr><th scope="row">${short(w)}</th>${AIS.map(([ai]) => `<td>${firstOf(c, q.slug, w, ai).map((e) => esc(nameOf(c, e))).join('<br>') || '-'}</td>`).join('')}</tr>`).join('')}</tbody></table></div>
<h2>이 질문을 한 손님이 오는 가게</h2>
<p>게임에서는 이 답을 들은 손님이 가게에 와요. 게임 속 이름은 모두 지어낸 것이고, 순서만 실제 답을 따라요.</p>
<div class="btns"><a class="btn go" href="{up}play/?shop=${c.shop}">${shopName} 열기</a></div>
</main>`,
  }));
}

write('sitemap.xml', `<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n${urls.map((u) => `<url><loc>${esc(u)}</loc><lastmod>${corners[0].retrieved}</lastmod></url>`).join('\n')}\n</urlset>\n`);
write('robots.txt', `User-agent: *\nAllow: /\n\nSitemap: ${SITE}/sitemap.xml\n`);

// the game, with the newest answers next to it: it reads them over the ones packed inside
const game = path.join(ROOT, 'dist-godot');
if (fs.existsSync(game)) {
  fs.cpSync(game, path.join(OUT, 'play'), { recursive: true });
  for (const id of [...corners.map((c) => c.id), 'names']) fs.cpSync(path.join(ROOT, `godot/data/genrank_${id}.json`), path.join(OUT, `play/data/genrank_${id}.json`));
  write('play/data/weeks.json', JSON.stringify({ latest: week, corners: corners.map((c) => c.id) }));
} else console.log('dist-godot이 없어 게임은 넣지 않았습니다.');
console.log(`페이지 ${urls.length}개를 dist-site에 만들었습니다.`);
