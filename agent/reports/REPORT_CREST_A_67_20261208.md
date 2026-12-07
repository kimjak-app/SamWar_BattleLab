# 큐 67 보고서: 세력 문양 뼈대 + 첫 4종 (2026-12-08, 클코드)

- 지시서: `agent/ORDER_CREST_A_67_20261208.md`, Drive 157·158(구조), 284(자르기 주의)
- 가지: `feature/crest-a-67-20261208` (시작 = 큐 66 가지 끝 `2a3d1457cad270bbee8df82ca04ba79bb70b1a08`)
- 코드 커밋: `91dbde81833d991a58f7d15f8574c89f4a9f9c0b` (tree `1543881713f3b7d280f08ebfdb55b2048e22fc14`)
- CI: 이 보고서 커밋에서 C-track과 Verify WorldMap3D가 돈다. 결과는 다음 큐 보고서에 적는다.
- 앞 큐 CI: 큐 61b 보고서 `4a9365c1` run 47898709599 초록. 큐 66 보고서 `2a3d1457`의 run은 이 보고서를 쓸 때 목록에 아직 없었다. 다음 보고서에 적는다.
- `worldmap_main.gd`와 엔진은 고치지 않았다.
- 멈추고 물은 것은 없다. 네 문양 모두 깨끗하게 잘려서 그림까지 넣었다.

## 1. 한 일
- 문양 목록 `data/worldmap/crest_catalog.json`(문양 id → 그림)과 배정표 `data/worldmap/faction_crest_assignment.json`(세력 id → 문양 id)을 만들었다.
- 배정표에 없는 세력과 빈 성은 중립 기본형(`neutral_default`, 지금까지 모든 세력이 쓰던 그림)을 쓴다.
- 3D 지도 깃발이 이 표를 읽는다. 깃발을 만들 때와 성 주인이 바뀔 때 문양이 색과 함께 바뀐다.
- 2D 성 표시는 같은 표에서 문양 id를 읽는 함수(`get_crest_id`)만 갖는다. 2D 지도에는 문양을 그리는 곳이 없어서 그림은 3D 깃발 한 곳에만 나온다.
- 저장에는 문양이 들어가지 않는다. 옛 저장은 그대로 열리고, 배정은 표 한 줄로 바꾼다.

## 2. 배정
| 세력 id | 화면 이름 | 문양 id |
|---|---|---|
| `player` | 조선 | `joseon_pine_moon` (굽은 솔과 달) |
| `goguryeo` | 고구려 | `goguryeo_samjogo` (세 발의 새) |
| `silla` | 신라 | `silla_crown` (세 갈래 금관) |
| `baekje_faction` | 백제 | `baekje_lotus` (세 잎 연꽃) |
| 그 밖의 모든 세력, 빈 성 | – | `neutral_default` |

## 3. 그림
- 원본: Drive `EASTWAR_세력문양/161_채비서_세력문양_4종정교화.png`. 시안 PNG는 저장소에 넣지 않았다.
- 금빛 문양만 남기고 둥근 테두리와 카드 배경은 뺐다. 흰색 한 가지 실루엣 + 투명 배경이며, 깃발에서 세력색으로 물든다(기존 공용 문양과 같은 방식). 161 예시의 깃발 바탕색은 쓰지 않았다.
- 파일: `assets/worldmap/crests/crest_<id>.png`(256×256), `crest_<id>_64.png`(64×64), 중립 기본형 사본 `crest_neutral_default.png`(128×128). 모두 9장.
- 중립 기본형은 `worldmap3d/textures/ui/crest_emblem.png`과 같은 파일이다. C-track CI가 3D 폴더를 읽지 않아서 사본을 따로 두었다.
- 크기는 깃발 문양 원판의 안쪽 원(그림 반지름의 0.33) 안에 문양 전체가 들어가게 맞췄다. 처음 잘랐을 때는 금테 위로 넘쳐서 줄였다.
- **한계 2가지:**
  - 시안에서 문양 한 개가 가로 110px쯤이라 256px 그림은 약 1.4배 키운 것이다. 가까이 보면 가장자리가 조금 물결친다. 채비서가 256px 이상 투명 낱장을 올리면 같은 파일 이름으로 바꾸면 된다.
  - 조선 솔과 달은 작은 크기(24px)에서 가지가 뭉개진다(록비서 283·284가 미리 적은 내용과 같다). 나머지 셋은 구분된다.
- 미리보기(문양 원판 위에 세력색으로 올린 것)는 Drive에 같이 올렸다.

## 4. 시험과 검증
- `tests/scripts/test_crest_a_67.gd` 19개 통과(C-track 목록에 추가): 목록·배정 파일, 그림 9장의 경로·크기·sha256·흰 실루엣, 미배정 = 중립, 표 한 줄로 교체, 2D 성 표시가 같은 표를 읽음, 저장 호환, 시안 원본이 저장소에 없음.
- `tests/scripts/test_worldmap3d_crest_67.gd` 12개 통과(Verify WorldMap3D가 돌림): 깃발 전체의 문양 = 주인의 배정 = 2D 값, 문양 높이 일정, 세력색 물들임, 주인이 바뀌면 문양도 바뀜.
- 다시 돌린 기존 시험 모두 통과: 3D 깃발 클릭(16), 3D 실제 화면(28), 색 일치(91), 세력 색표(4), 구운 길(513), 길(172), HUD 배치(578), HUD 연결 3D(70), 어댑터·호스트·카메라, 재야 66(35).
- CI 검증기 73개 모두 통과.
- 실제 F6 화면 캡처는 하지 않았다. 위 미리보기는 그림을 합성한 것이다.

## 5. 새 파일
- `scripts/worldmap/crest_catalog.gd`(`WorldMapCrestCatalog`), 데이터 2개, 그림 9장, 시험 2개
- 고친 파일: `worldmap3d/scripts/worldmap_city_banner.gd`(`set_faction_crest`), `worldmap3d/scripts/worldmap3d_root.gd`(주인 바뀔 때 한 줄), `scripts/worldmap_city_marker.gd`(`get_crest_id`)
