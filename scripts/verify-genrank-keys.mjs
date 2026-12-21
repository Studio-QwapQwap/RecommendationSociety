/**
 * One-shot live GenRank.com API v2 category key auditor.
 * Reads GENRANK_API_KEY strictly from workers/genrank-proxy/.dev.vars (never logs or commits it).
 * Costs ONLY 1 API request (`GET /categories?language=ko&limit=1000`).
 */
import fs from 'node:fs';
import path from 'node:path';
import { ALL_SECTOR_PACKS } from '../src/sim/sectors/index.ts';

const devVarsPath = path.resolve('workers/genrank-proxy/.dev.vars');
if (!fs.existsSync(devVarsPath)) {
  console.error('❌ workers/genrank-proxy/.dev.vars 파일이 없습니다. .dev.vars.example을 복사해 GENRANK_API_KEY를 입력해 주세요.');
  process.exit(1);
}

const raw = fs.readFileSync(devVarsPath, 'utf8');
const match = raw.match(/^GENRANK_API_KEY\s*=\s*(.+)$/m);
const apiKey = match?.[1]?.trim().replace(/^["']|["']$/g, '');
if (!apiKey || apiKey.includes('paste_your_key')) {
  console.error('❌ .dev.vars 안에 유효한 GENRANK_API_KEY가 없습니다.');
  process.exit(1);
}

const res = await fetch('https://www.genrank.com/api/v2/categories?language=ko&limit=1000', {
  headers: { Authorization: `Bearer ${apiKey}`, Accept: 'application/json' },
});
if (!res.ok) {
  console.error(`❌ GenRank API 응답 오류: HTTP ${res.status}`);
  process.exit(1);
}

const json = await res.json();
const liveCats = json.categories ?? [];
const byKey = new Map(liveCats.map((c) => [c.key, c]));

console.log(`✅ GenRank.com 한국어 인덱스 카테고리 ${liveCats.length}개 조회 성공!\n`);
for (const pack of ALL_SECTOR_PACKS) {
  const exact = byKey.get(pack.genrankPrimaryKey);
  if (exact) {
    console.log(`  ✔ [${pack.code}] ${pack.nameKo} -> ${pack.genrankPrimaryKey} (brands: ${exact.brands}, questions: ${exact.questions})`);
  } else {
    const fuzzy = liveCats.find(
      (c) =>
        c.name_ko?.includes(pack.nameKo.slice(0, 2)) ||
        c.key?.includes(pack.genrankPrimaryKey.split('-').slice(-1)[0]),
    );
    console.log(
      `  ⚠ [${pack.code}] ${pack.nameKo}: "${pack.genrankPrimaryKey}" 미일치 -> 추천 후보: ${fuzzy ? `${fuzzy.key} (${fuzzy.name_ko})` : '수동 확인 필요'}`,
    );
  }
}
