# 추천사회 (Recommendation Society)

> **AI에게 추천받지 못하면 존재하기조차 어려워지는 도시 — 추천받는 것과 사랑받는 것은 같은 것일까?**  
> 개발: Studio QwapQwap · 플랫폼: PC·모바일 웹 · 출처 데이터: [GenRank.com](https://www.genrank.com) API v2

《추천사회》는 현실의 AI 추천 순위 데이터([GenRank.com](https://www.genrank.com))를 단순 대시보드로 보여주는 대신, **근미래 도시 상권의 경제·유행·시민 행동과 사회 풍자**로 재해석한 상점 경영 시뮬레이션 게임입니다.

---

## 핵심 특징 (실제 구현 기준)

1. **실제 GenRank.com API v2.12.0 연동 (이중 레이어 매핑)**
   - 게임 내 상품·브랜드는 100% 가상 브랜드로 구성하여 법적 리스크 없이 품질 편차와 사회 풍자를 자유롭게 구현합니다.
   - 각 업종의 AI 추천 지수(`aiVisibility`), 주간 변동(`trendMomentum`), 6개 AI 서비스별 편차(`/matrix`), 인용 출처(`/citations`)는 Cloudflare Workers 프록시를 통해 실제 GenRank.com 데이터와 동기화됩니다.
   - 시장 브리핑의 **`[📡 현실 GenRank 원본 보기]`**에서 가공 없는 실제 순위·에디션·출처 링크를 투명하게 확인할 수 있으며, `LIVE` / `CACHED` / `SIMULATION_FALLBACK` 상태를 명확히 구분 표기합니다.
2. **29개 업종 × 3대 운영 엔진 (`SectorPack` 아키텍처)**
   - **요식·제조형 (15개):** 치킨, 햄버거, 피자, 떡볶이·분식, 마라탕, 족발·보쌈, 샐러드·포케, 도시락, 커피 전문점, 베이커리·디저트, 한/중/일/양식당, 밀키트 *(식자재 등급·신선도 · 주방 설비 3종 · 개인 창업 전용 신메뉴 개발)*
   - **리테일·전문판매점형 (11개):** 전자기기·가젯(게이밍/방송/기본), 무인 아이스크림점, 슈퍼마켓·생활종합점(다이소형), 그로서리, 뷰티, 패션, 홈·리빙, 반려동물, 건강·웰빙, 스포츠·아웃도어, 악기 판매점 *(세부 코너 · 품질 검수 · Tier 1~3 브랜드 · 무인 옵션)*
   - **공간·멤버십형 (3개):** 피트니스(헬스장), 스터디 카페, 뷰티·미용 서비스 *(좌석/기구 수용량 · 쾌적도 정비 · 시간권/월정기권 자동 갱신)*
3. **프랜차이즈 가맹 vs 개인 독립 창업 & 유연한 무한 확장**
   - **프랜차이즈 가맹:** 개업 첫날부터 AI 추천 상위 버프를 받지만 가맹비·로열티와 신메뉴 제한을 감수합니다.
   - **개인 독립 창업:** AI 추천 0점(지나가는 AI 맹신형 손님이 스쳐 지나감)에서 출발해 신메뉴·검수·점주 큐레이션으로 단골을 쌓고, 중후반에 **본점 플래그십 심화 / 내 브랜드 프랜차이즈 2호점 / 신규 업종 별관**으로 확장합니다.
   - **진행 방식:** 표준 결산(28일 → 무한 이어하기) / 빠른 체험(14일 → 무한 이어하기) / 자유 경영(기한 없음) 3모드 지원.
4. **살아있는 2D 상점·거리 (PixiJS v8 + React 19)**
   - 차가운 시안색 AI 유입 발길 vs 따뜻한 금빛 단골 발길, 도시 다양성 지수에 따라 변하는 이웃 가게 간판, 시간대(아침→노을→밤) 및 날씨(맑음/비/유행특보) 연출.

---

## 기술 구조

```
GenRank.com API v2.12.0 (CORS 미지원 · 서버 전용 Bearer grk_*)
        │
        ▼
Cloudflare Workers 프록시 (workers/genrank-proxy)
  - GENRANK_API_KEY Secret 격리 (클라이언트/GitHub 노출 0)
  - Edge Cache + Supabase PostgreSQL 주간 스냅샷 캐싱
  - 장애 시 마지막 정상 캐시 자동 폴백
        │
        ▼
순수 TypeScript 시뮬레이션 엔진 (src/sim/) + Zustand (src/store/)
        │
        ▼
PixiJS v8 2D 거리·상점 캔버스 (src/game/) + React 19 UI (src/ui/)
```

---

## 로컬 실행 및 발급받은 GenRank API 키 연결 방법

### 1. 프론트엔드 실행
```bash
npm install
npm run dev
```
브라우저에서 `http://localhost:5173` 접속 (프록시 없이도 검증된 오프라인 스냅샷으로 즉시 플레이 가능).

### 2. 발급받은 `GENRANK_API_KEY`로 실제 LIVE 데이터 연결하기
> **보안 주의:** API 키는 절대 `src/`나 GitHub에 넣지 말고, `workers/genrank-proxy/.dev.vars`(gitignored)에만 보관하세요.

```bash
cd workers/genrank-proxy
npm install
cp .dev.vars.example .dev.vars
# .dev.vars 파일을 열어 GENRANK_API_KEY=grk_... 입력 후 저장
npm run dev
```
로컬 프록시(`http://127.0.0.1:8787`)가 실행된 상태에서 게임 내 `📰 시장·AI` → **`↻ 실데이터 갱신`**을 누르면 `LIVE` 배지와 함께 실제 GenRank.com 주간 지수가 즉시 반영됩니다.

### 3. 시뮬레이션 밸런스 테스트 및 프로덕션 빌드
```bash
npm run typecheck   # TypeScript 정적 검사
npm run test:sim    # 고정 시드 29개 업종·4대 전략 밸런스 테스트
npm run build       # 프로덕션 번들 빌드
```

---

## 데이터 출처 및 라이선스 표기
- 본 게임의 외부 AI 추천 지수 데이터 출처는 **[GenRank.com](https://www.genrank.com)**입니다.
- 게임 내 가상 브랜드의 품질·리뷰·풍자 이벤트는 시뮬레이션 연출이며, GenRank.com 원본 팩트 뷰어의 실존 브랜드 평가와 무관합니다.
