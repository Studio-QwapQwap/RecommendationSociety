// One day at the bakery, worked out on the page: who asks which AI, what they hear, what they buy or leave without.
// The numbers and the steps are the game's own (godot/data/diner_bakery.json, godot/scripts/sim/bakery.gd); left out are
// baking, freshness, the queue and the sale at closing time. The page is built with the same function, so a result is
// there before any script runs.

/** The same guests every time for the same week. */
function dice(seed) {
  let a = 2166136261;
  for (const ch of seed) a = Math.imul(a ^ ch.charCodeAt(0), 16777619);
  return () => {
    a = (a + 0x6d2b79f5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

/** Which of an AI's first five places a guest settles on; those on a shared place split its chances. said: [[place id or "", rank]…] */
export function pick(said, chances, roll) {
  const list = said.filter((p, i) => p[0] === '' || said.findIndex((x) => x[0] === p[0]) === i);
  let r = roll * chances.slice(0, Math.min(list.length, 5)).reduce((a, b) => a + b, 0);
  for (let i = 0; i < list.length;) {
    const tied = list.filter((x) => x[1] === list[i][1]);
    const chance = chances.slice(i, Math.min(i + tied.length, 5)).reduce((a, b) => a + b, 0);
    if (r < chance) return tied[Math.min(Math.floor((r / chance) * tied.length), tied.length - 1)][0];
    r -= chance;
    i += tied.length;
  }
  return '';
}

export function guestsOf(d) {
  const roll = dice(d.week);
  const out = [];
  for (let k = 0; k < d.teams; k++) {
    const part = k / (d.teams - 1) < 0.36 ? 0 : k / (d.teams - 1) < 0.76 ? 1 : 2; // morning, noon, evening as in the game
    const why = d.reasons[roll() < d.reasons[0].chance[part] ? 0 : 1];
    let r = roll();
    const ai = d.ais.find((x) => (r -= x.share) < 0) ?? d.ais[0];
    const asks = roll() < d.asks;
    const heard = pick(d.answers[why.question][ai.id] ?? [], d.pick, roll());
    out.push({ n: k, type: d.types[k % d.types.length], why: why.id, want: why.buys[Math.floor(roll() * why.buys.length)], ai: asks ? ai.name : '', heard: asks ? heard : '', leaves: roll() < d.givesUp });
  }
  return out;
}

/** trays: {bread id: how many}. Every guest in turn walks along what is left. */
export function runDay(d, trays) {
  const left = Object.fromEntries(d.breads.map((b) => [b.id, (trays[b.id] ?? 0) * d.tray]));
  const baked = Object.values(left).reduce((a, b) => a + b, 0);
  const sum = { got: 0, other: 0, lost: 0, rest: 0, sales: 0, sold: 0, cost: d.breads.reduce((n, b) => n + left[b.id] * b.cost, 0) };
  const guests = guestsOf(d).map((g) => {
    const want = d.places.find((p) => p.id === g.heard);
    const ours = want && d.breads.find((b) => b.place === want.id);
    const bag = [];
    let gone = false;
    if (want && !(ours && left[ours.id] > 0)) gone = !ours && g.leaves;
    while (!gone && bag.length < g.want) {
      const pull = (b) => {
        const same = bag.filter((x) => x === b).length;
        const n = b.suits[g.type] - d.same * same;
        return b === ours && same < (g.why === 'pilgrim' ? d.gift : 1) ? Math.max(n, 100 - same) : n;
      };
      const best = d.breads.filter((b) => left[b.id] > 0 && pull(b) >= d.enough).sort((a, b) => pull(b) - pull(a))[0];
      if (!best) break;
      left[best.id]--;
      bag.push(best);
    }
    for (const b of bag) { sum.sales += b.price; sum.sold++; }
    const mark = !want ? 'rest' : bag[0] && bag[0] === ours ? 'got' : bag.length ? 'other' : 'lost';
    sum[mark]++;
    return { ...g, mark, want: want ?? null, ours: !!ours, bag: bag.map((b) => b.id) };
  });
  return { guests, left, baked, over: baked - sum.sold, heard: sum.got + sum.other + sum.lost, earned: sum.sales - sum.cost, ...sum };
}

const won = (n) => `${n < 0 ? '-' : ''}₩${Math.abs(n).toLocaleString('ko-KR')}`;
const LINE = {
  got: (g) => `${g.ai}에게 물어보고 왔어요. 찾던 빵이 있네요!`,
  other: (g) => (g.ours ? '찾던 빵이 벌써 없네요. 다른 걸 담을게요.' : `${g.want.flavor}은 없네요. 그래도 다른 빵이 좋아 보여요.`),
  lost: (g) => `${g.ai}한테 ${g.want.name} 얘기를 듣고 왔는데, ${g.want.flavor}이 없네요.`,
};

/** What to try next, from this result alone. */
function advice(d, r) {
  const out = d.breads.find((b) => r.left[b.id] === 0 && r.guests.some((g) => g.want?.id === b.place && g.mark !== 'got'));
  const most = [...d.breads].sort((a, b) => r.left[b.id] - r.left[a.id])[0];
  if (out) return `${out.name}을 찾은 손님이 못 사고 갔어요. 한 판 더 구워 볼까요?`;
  if (r.left[most.id] >= d.tray) return `${most.name}이 ${r.left[most.id]}개 남았어요. 한 판 줄여 볼까요?`;
  if (r.lost) return '우리 가게에 없는 맛을 찾다 간 손님이 있어요. 게임에서는 새 빵을 개발해서 붙잡을 수 있어요.';
  return '찾던 빵을 거의 다 만났어요. 게임에서는 직접 굽고 진열해 보세요!';
}

export function resultOf(d, r) {
  const words = { got: '찾던 빵을 산 손님', other: '다른 빵을 산 손님', lost: '그냥 돌아간 손님', rest: '그 밖의 손님' };
  const say = ['got', 'lost', 'other'].map((m) => r.guests.find((g) => g.mark === m)).filter(Boolean).slice(0, 2);
  return `<p class="sum"><b>손님 ${d.teams}팀 중 ${r.heard}팀이 AI 추천을 듣고 왔어요</b></p>
<div class="queue" aria-hidden="true">${r.guests.map((g, i) => `<i class="${g.mark}" style="--n:${g.n % 17};--i:${i}"></i>`).join('')}</div>
<ul class="marks">${Object.entries(words).map(([m, t]) => `<li class="${m}">${t} <b>${r[m]}팀</b></li>`).join('')}</ul>
${say.map((g) => `<p class="say ${g.mark}">“${LINE[g.mark](g)}”</p>`).join('')}
<p class="till">빵 ${r.baked}개 중 ${r.sold}개 판매, ${r.over}개 남음. 매출 ${won(r.sales)} − 재료비 ${won(r.cost)} = <b>${won(r.earned)}</b></p>
<p class="advice">${advice(d, r)}</p>`;
}

/** On the page: three counters, one button, the result in place. */
export function open(box) {
  const d = JSON.parse(box.querySelector('script').textContent);
  const trays = { ...d.start };
  const key = 'trial-best';
  const out = box.querySelector('.outcome');
  const best = box.querySelector('.best');
  const read = () => { try { return JSON.parse(localStorage.getItem(key)) ?? {}; } catch { return {}; } };
  const showBest = () => { const b = read(); best.textContent = b.week === d.week ? `이번 주 내 최고 기록 ${won(b.earned)}` : ''; };
  const draw = () => {
    const all = Object.values(trays).reduce((a, b) => a + b, 0);
    box.querySelectorAll('[data-bread]').forEach((row) => {
      const id = row.dataset.bread;
      row.querySelector('output').textContent = `${trays[id]}판`;
      row.querySelector('.less').disabled = trays[id] === 0;
      row.querySelector('.more').disabled = all >= d.room;
    });
  };
  box.querySelectorAll('[data-bread]').forEach((row) => {
    const change = (by) => () => { trays[row.dataset.bread] += by; draw(); };
    row.querySelector('.less').onclick = change(-1);
    row.querySelector('.more').onclick = change(1);
  });
  box.querySelector('.bake').onclick = () => {
    const r = runDay(d, trays);
    out.innerHTML = resultOf(d, r);
    out.classList.remove('fresh');
    void out.offsetWidth; // start the guests again
    out.classList.add('fresh');
    const b = read();
    try { if (b.week !== d.week || r.earned > b.earned) localStorage.setItem(key, JSON.stringify({ week: d.week, earned: r.earned })); } catch { /* private window: no record */ }
    showBest();
  };
  box.classList.add('on');
  draw();
  showBest();
}
