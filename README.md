# 추천사회

**AI가 추천한 가게로 손님이 몰리는 거리에서, 내 가게를 꾸리는 도트 경영 게임입니다.**

손님은 [GenRank.com](https://www.genrank.com/ko-kr)이 매주 측정한 실제 AI 답을 듣고 가게에 옵니다. 순위를 따라 발주할지, 순위에 없는 메뉴로 단골을 만들지는 사장님이 정합니다. 어느 쪽도 정답은 아니고, 작은 가게로 남아도 괜찮습니다.

만든 곳: Studio QwapQwap · 엔진: Godot 4.7 · 브라우저와 휴대폰에서 설치 없이 실행

| 컴퓨터 | 휴대폰 |
| --- | --- |
| ![화덕 피자집에서 손님들이 식사하는 화면](site/img/shop-pizza.png) | ![휴대폰에서 한 판을 나누는 화면](site/img/phone.png) |

## 할 수 있는 일

- **치킨집:** 튀기고, 양념하고, 식탁으로 나릅니다. 유명 체인에 가맹하거나 내 메뉴를 만듭니다.
- **화덕 피자집:** 입맛이 다른 일행을 보고 한 판을 통판, 반반, 네 칸으로 나눕니다. 화덕의 불과 피자를 돌봅니다.
- **햄버거집:** 손님마다 빼고 더해 달라는 것이 다릅니다. 주문표를 보고 한 층씩 직접 쌓습니다.
- **떡볶이집:** 큰 판을 저으며 졸이고, 매운 걸 못 먹는 손님에게는 국물을 건넵니다. 학교가 끝나면 학생들이 옵니다.
- **카페:** 커피를 두 잔씩 뽑습니다. 손님마다 AI에게 다른 질문을 하고 옵니다.
- **빵집:** 내일 구울 반죽을 전날 저녁에 정하고, 남은 빵은 마감 전에 싸게 팝니다.
- **미용실:** 아침에 예약표를 짜고, 염색약이 스미는 동안 옆 손님 머리를 자릅니다.
- **헬스장:** 운동 코스를 짜고 기구를 놓습니다. 자세가 흔들리는 회원 곁에서 박자를 세어 줍니다.
- **전자기기 매장:** 순위를 보고 발주하고, 매대를 바닥에 직접 놓습니다.

실제 한 주가 게임의 하루입니다. 영업 중에는 순위가 바뀌지 않고, 저장했다가 다시 열어도 그날의 손님은 그대로입니다. 일주일이 지나면 그동안의 장사를 돌아보는 장면이 나오고, 그 뒤에도 계속할 수 있습니다.

## 실제 자료와 지어낸 것

| | 실제 | 지어낸 것 |
| --- | --- | --- |
| 질문, AI별 순서, 측정 주 | GenRank.com 자료 그대로 | |
| 가게, 회사, 상품 이름과 값 | | 모두 가상 |
| 손님의 성격과 하루 매출 | | 게임 규칙으로 계산 |

실제 이름은 게임 안의 "AI들이 실제로 한 답" 창과 질문별 페이지에서만 보여 줍니다. AI가 답한 문장은 어디에도 싣지 않습니다. 자료가 없을 때를 위한 테스트 자료는 화면에 테스트라고 적혀 나옵니다.

## 쓰는 GenRank API

`https://www.genrank.com/api/v2`

| 경로 | 쓰는 곳 |
| --- | --- |
| `/categories/{key}/questions` | 업종마다 어떤 질문이 측정되는지 찾기 |
| `/questions/{slug}/results?language=ko&week=…` | 주차별로 AI마다 말한 이름과 순서, 인용한 출처 |
| `/questions/{slug}/history` | 질문의 지난 주차 확인 |

API 키는 `GENRANK_API_KEY` 환경 변수나 배포 Secret으로만 읽습니다. 게임과 이 저장소에는 들어 있지 않습니다.

```
GenRank API ─ scripts/update-genrank.mjs ─ data/genrank/ (이름, 순서, 출처만)
                                              ├ scripts/build-godot-genrank.mjs ─ 게임이 읽는 자료
                                              └ scripts/build-site.mjs ─ 소개 페이지, 질문별 페이지
```

매주 받는 일은 `.github/workflows/weekly-rankings.yml`이 맡습니다. 저장소 설정에서 켜기 전에는 정해진 시간에 돌지 않습니다.

새 주차를 받지 못하면 마지막으로 받은 자료로 열리고, 화면에 어느 주차인지 적혀 나옵니다.

## 실행하기

게임만 볼 때는 [Godot 4.7](https://godotengine.org/)로 `godot/project.godot`을 열고 실행합니다. 자료가 저장소에 들어 있어서 API 키가 필요하지 않습니다.

브라우저판과 소개 페이지를 만들 때:

```sh
godot --headless --path godot --export-release Web ../dist-godot/index.html
SITE_URL=https://주소 node scripts/build-site.mjs
python -m http.server 8792 --directory dist-site
```

새 주차를 받을 때 (키 필요):

```sh
GENRANK_API_KEY=… node scripts/update-genrank.mjs
```

게임을 처음부터 끝까지 스스로 해 보는 시험:

```sh
godot --path godot --fixed-fps 60 res://tests/play_diner.tscn -- --out=<폴더> --days=3 --pizza
```

이 시험은 저장 파일을 덮어쓰므로 다른 `APPDATA`에서 실행해야 합니다.

## 폴더

| 폴더 | 내용 |
| --- | --- |
| `godot/` | 게임. `scripts/sim`은 규칙, `scripts/world`는 가게 안, `scripts/ui`는 창, `art_src`는 도트 그림을 만드는 코드 |
| `data/genrank/` | GenRank.com에서 추린 순위와 출처 |
| `site/`, `scripts/` | 소개 페이지와 자료를 만드는 코드 |
| `src/`, `workers/` | Godot로 옮기기 전의 첫 웹 버전 (지금 게임에는 쓰지 않음) |

## 출처와 도움

- 순위 자료: [GenRank.com](https://www.genrank.com/ko-kr)
- 글꼴: [Galmuri](https://github.com/quiple/galmuri) (SIL Open Font License 1.1, `godot/assets/fonts/Galmuri-LICENSE.txt`)
- 도트 그림 도구: `.agents/skills/pixel-dot-art` (라이선스는 그 폴더의 `LICENSE`)
- AI 도구: Claude로 기획 초안, 코드, 도트 그림 제작을 도왔습니다. 방향과 이름, 규칙은 Studio QwapQwap이 정했습니다.
