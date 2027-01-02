# 추천사회

**AI가 추천한 가게로 손님이 몰리는 거리에서, 내 가게를 꾸리는 도트 경영 게임입니다.**

[**바로 플레이**](https://studio-qwapqwap.github.io/RecommendationSociety/play/) · [빵집 하루 체험](https://studio-qwapqwap.github.io/RecommendationSociety/#try) · [이번 주 AI 추천 순위 보기](https://studio-qwapqwap.github.io/RecommendationSociety/q/)

> “AI가 추천한 꿀버터 치킨, 여기에도 있나요?”

손님이 찾는 맛이 메뉴판에 없습니다. 비슷한 메뉴를 권할까요? 아니면 내일은 아예 새 메뉴를 만들어 볼까요?

PC와 휴대폰에서 설치 없이 즐길 수 있어요. 아홉 가지 업종 중 하나를 골라 가게 이름을 짓고 첫 영업을 시작하세요.

| 화덕 피자집 · PC | 피자 나누기 · 휴대폰 |
| --- | --- |
| ![손님들이 식사하는 화덕 피자집](site/img/shop-pizza.png) | <img src="site/img/phone.png" width="160" alt="휴대폰에서 손님 취향에 맞춰 피자를 나누는 화면"> |

## 어떤 가게를 열까요?

| 가게 | 사장님이 하는 일 |
| --- | --- |
| 치킨집 | 체인에 가맹하거나 나만의 양념으로 새 메뉴를 개발해요. |
| 화덕 피자집 | 일행의 입맛에 맞춰 한 판을 반반이나 네 칸으로 나눠요. |
| 햄버거집 | 주문표에서 뺄 재료와 더할 재료를 확인하고 한 층씩 쌓아요. |
| 떡볶이집 | 하교 시간에 맞춰 떡볶이를 졸이고, 매워하는 손님에게 국물을 건네요. |
| 카페 | 손님마다 다른 주문을 받아 커피를 두 잔씩 내려요. |
| 빵집 | 전날 저녁에 반죽을 정하고, 마감 전에는 남은 빵을 할인해요. |
| 미용실 | 아침에 예약표를 짜고 염색약이 스미는 동안 옆 손님의 머리를 자르고 감겨 줘요. |
| 헬스장 | 운동 코스를 짜고 자세가 흔들리는 회원 곁에서 박자를 세어 줘요. |
| 전자기기 매장 | 추천 순위를 보고 상품을 발주한 뒤 매대를 직접 배치해요. |

## 소개 페이지에서 볼 수 있는 것

| 페이지 | 내용 |
| --- | --- |
| [첫 화면](https://studio-qwapqwap.github.io/RecommendationSociety/) | 구울 빵을 정하면 그 자리에서 손님 25팀의 결과가 나오는 빵집 체험과 이번 주 상권 소식 |
| [가게별 페이지](https://studio-qwapqwap.github.io/RecommendationSociety/shop/) | 아홉 업종의 이번 주 1위와 상권 소식. 예: [화덕 피자집](https://studio-qwapqwap.github.io/RecommendationSociety/shop/pizza/) |
| [질문별 페이지](https://studio-qwapqwap.github.io/RecommendationSociety/q/) | 질문마다 따로 있는 주소와 여섯 AI의 답. 예: [빵지순례 빵집](https://studio-qwapqwap.github.io/RecommendationSociety/q/cafes-best-general-6/) |
| [찾은 사실](https://studio-qwapqwap.github.io/RecommendationSociety/facts/) | 1위가 언제 바뀌는지 센 결과와 세는 방법, 한계 |

## 실제 AI 추천이 게임에 어떻게 반영되나요?

[GenRank.com](https://www.genrank.com/ko-kr)이 매주 측정한 AI별 추천 순위가 손님이 찾는 상품과 가게에 영향을 줍니다. **게임 속 하루에는 실제 한 주의 순위**가 반영돼요. 영업 도중에는 순위가 바뀌지 않고, 저장했다가 이어 해도 그날의 손님은 그대로예요.

게임의 **AI들이 실제로 한 답**에서 질문별 추천 순서와 측정 주차를 확인할 수 있어요. 거리의 가게와 상품은 가상이며, 손님의 성격과 매출은 게임 규칙에 따라 달라집니다.

<details>
<summary>개발 정보 · 로컬 실행과 GenRank.com API</summary>

[Godot 4.7](https://godotengine.org/)에서 [godot/project.godot](godot/project.godot)을 열고 F5를 누르세요. 저장소에 포함된 순위 자료로 바로 실행됩니다.

| GenRank.com API v2 경로 | 용도 |
| --- | --- |
| `/categories/{key}/questions` | 업종별 질문 찾기 |
| `/questions/{slug}/history` | 측정된 주차 확인 |
| `/questions/{slug}/results?language=ko&week=…` | 주차별 AI 추천 순위와 출처 확인 |

| 찾는 것 | 파일 |
| --- | --- |
| 소개 페이지와 질문별 주소 | [scripts/build-site.mjs](scripts/build-site.mjs), 빵집 체험 [site/trial.js](site/trial.js) |
| 소개 페이지의 휴대폰 배치 | [site/style.css](site/style.css)의 `@media (max-width: 760px)` |
| 게임의 휴대폰 세로 화면 | [godot/scripts/main.gd](godot/scripts/main.gd)와 `UiStyle.portrait`을 쓰는 화면들 |
| 게임을 받지 못했거나 오래 걸릴 때의 안내 | [godot/web/shell.html](godot/web/shell.html) |
| 새 순위를 받지 못했을 때의 안내와 "순위 다시 받기" | [godot/scripts/ui/title_screen.gd](godot/scripts/ui/title_screen.gd) |
| 매주 새 순위를 받는 작업 | [.github/workflows/weekly-rankings.yml](.github/workflows/weekly-rankings.yml) |

<img src="site/img/trouble.png" width="200" alt="게임을 열지 못했을 때 나오는 안내. 다시 시도 단추와 소개 페이지로 가는 단추가 있다.">

</details>

## 제작 및 출처

- 제작 · **스튜디오 쾁쾁 (Studio QwapQwap)**
- 순위 자료 출처: [GenRank.com](https://www.genrank.com/ko-kr)
- 글꼴 · [Galmuri](https://github.com/quiple/galmuri) ([SIL Open Font License 1.1](godot/assets/fonts/Galmuri-LICENSE.txt))
- 도트 제작 도구 · [pixel-dot-art](.agents/skills/pixel-dot-art) ([라이선스](.agents/skills/pixel-dot-art/LICENSE))
- AI 활용 · 기획 초안, 코드, 도트 제작에 Claude와 Codex를 활용했습니다.
