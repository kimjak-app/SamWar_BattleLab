# 큐 62 보고서: 세력 색 34개 확정 (2026-12-08, 클코드)

- 지시서: `agent/ORDER_FACTION_COLORS_62_20261208.md` (채비서 Drive 310, 록비서 311 조건부 동의, 클코치 07:50)
- 가지: `feature/faction-colors-62-20261208` (시작 = 큐 74 가지 끝 `a965323a05e5a25f5e11abddc25ce0fd88dd605c`)
- 코드 커밋: `e005bbfd9fdee6a257f5035731003488d21eaa9a` (tree `ab1c45e756350d93a0a38255dbd272b654546bc3`)
- CI: 이 보고서 커밋에서 C-track과 Verify WorldMap3D가 돈다.
- 앞 큐 CI: 큐 74 `a965323a` run 47946993454는 이 보고서를 쓸 때 도는 중(지금까지 실패한 묶음 없음). 큐 73 run 47935024197 초록. 큐 72 run 47931913739 빨강 = 불안정 시험 `[ARROWS]` 하나뿐.
- `worldmap_main.gd`와 엔진은 고치지 않았다. 멈추고 물은 것은 없다.

## 1. 한 일
- `worldmap3d/maps/eastasia/map_config.json`의 `territory.faction_palette`에서 지시서의 34키만 310 값으로 바꿨다. 기존 13키는 글자 그대로다(바꾸기 전·후 JSON을 비교해 34키와 임시 표시 두 칸 말고는 같음을 확인).
- `faction_palette_temporary`를 빈 목록으로 만들었다(임시 색 0개). 옆의 설명 글도 고쳤다.
- 스크린샷: `agent/evidence/faction_colors_62_20261208/worldmap_start_1920x1080.png`(새 게임 시작 화면, 1920×1080, 기존 캡처 도구 `tools/worldmap_capture.gd`).

## 2. 세력색을 읽는 곳 (지시서 2번)
모두 같은 표 하나를 읽는다. 따로 가진 색 표는 없었다.
- 3D 지도(영토·깃발·성 표시): `worldmap3d/scripts/worldmap3d_root.gd`가 `faction_palette`를 읽는다.
- 2D 지도 점·영토·편집 미리보기: `scripts/worldmap_city_marker.gd`의 `OWNER_COLORS`가 같은 파일에서 읽어 온다(복사본 아님). `worldmap_territory_controller.gd`, `worldmap_territory_test_controller.gd`, `worldmap_16x9_editor_preview.gd`가 이것을 쓴다.
- 전투 화면과 `worldmap_main.gd`에는 세력색 표가 없다(검색으로 확인).
- 같은 파일의 `faction_palette_game_owner_colors`(13키)와 `faction_palette_v3_original`(2키)은 옛 기록이고 새 34키가 들어 있지 않아 손대지 않았다.

## 3. 거리 표 (OKLab ×100, `tools/faction_color_distance.py`)
채비서 310·록비서 311 수치와 같게 나온다: 새 색 포함 쌍 최저 **8.10**(서량–토번), 이웃 최저 **14.46**(초–돌궐), 고정 13색끼리 두 예외 **5.77**(백제–고구려), **7.32**(오다–촉). HEX 중복 0.

47색 전체 (1081쌍, 낮은 순 8개)

| 세력 A | 세력 B | 거리 |
|---|---|---|
| baekje_faction | goguryeo | 5.77 |
| oda | shu | 7.32 |
| tibet | xiliang | 8.10 |
| gokturk | jurchen_jin | 8.12 |
| dong_zhuo | tibet | 8.19 |
| liu_biao | wuyue | 8.20 |
| hojo | mori | 8.22 |
| dong_zhuo | wuge | 8.22 |

새 34색이 들어간 쌍 (1003쌍, 낮은 순 8개)

| 세력 A | 세력 B | 거리 |
|---|---|---|
| tibet | xiliang | 8.10 |
| gokturk | jurchen_jin | 8.12 |
| dong_zhuo | tibet | 8.19 |
| liu_biao | wuyue | 8.20 |
| hojo | mori | 8.22 |
| dong_zhuo | wuge | 8.22 |
| dong_zhuo | liao | 8.25 |
| nanman | song | 8.27 |

고정 13색끼리 (78쌍, 낮은 순 4개)

| 세력 A | 세력 B | 거리 |
|---|---|---|
| baekje_faction | goguryeo | 5.77 |
| oda | shu | 7.32 |
| silla | toyotomi | 8.89 |
| kyushu_faction | tokugawa | 9.37 |

기본 배치 이웃 (119쌍, 낮은 순 8개)

| 세력 A | 세력 B | 거리 |
|---|---|---|
| chu | gokturk | 14.46 |
| goguryeo | player | 14.53 |
| gokturk | han | 14.62 |
| chu | dong_zhuo | 15.16 |
| southern_han | wuge | 15.18 |
| chosokabe | toyotomi | 15.27 |
| baekje_faction | silla | 15.48 |
| jurchen_jin | qing | 15.64 |

- 이웃 쌍 수가 310의 108쌍이 아니라 119쌍이다. 나는 "성마다 가장 가까운 점유 성 4곳 + 육로·해로로 직접 이어진 성"으로 셌다. 최저값과 그 쌍은 같다. 차이는 세는 법(해로를 넣는 범위 등)에서 온 것으로 보이나 310에 목록이 없어 맞춰 보지는 못했다.

## 4. 알아야 할 것
1. **남만·송이 빈 성 회색과 가깝다.** 빈 성 깃발·영토는 회색(`Color.GRAY`, #BEBEBE)이다. 이 회색과의 거리는 남만 #86BFB4 **7.29**, 송 #BABF86 **7.77**로 8 아래다(그다음은 요동 공손 9.51, 가야 9.60, 우에스기 10.04). 310·311 계산에는 회색이 들어 있지 않았다. 지시서 범위가 아니라 색은 그대로 두고 시험에서는 기록만 한다. 스크린샷에서 직접 보고 정해 달라.
2. **"회색 아님" 기준을 낮췄다.** 기존 시험은 "채도 0.35 이상"이었는데 새 색 다섯(돌궐·송·우에스기·요동 공손·남만)이 0.30이다. 확정된 색에 맞춰 기준을 0.29로 내렸다(시험 3곳).
3. **이웃 "색상 30도" 규칙은 없앴다**(241에서 확인하라고 한 것). 그 규칙은 임시 색을 만들던 도구(`tools/make_faction_palette_temp.py`)의 규칙이었고 `test_factions_211_58.gd`가 강제하고 있었다. 새 색은 색상 각도가 아니라 OKLab 거리로 골랐으므로 그 검사를 "이웃 OKLab 14 이상"으로 바꿨다.
4. 임시 색 도구는 지우지 않았다. 표에 없는 세력에만 색을 더하는 도구라, 지금 다시 돌려도 아무것도 바꾸지 않는다.

## 5. 기대값을 바꾼 시험
| 시험 | 바꾼 것 |
|---|---|
| `test_worldmap_faction_palette.gd` | 임시 목록 = 34개 → 0개. 채도 기준 0.35 → 0.29 |
| `test_worldmap3d_faction_palette.gd` | 깃발 채도 기준 0.35 → 0.29 |
| `test_factions_211_58.gd` | 임시 34개 → 0개. 채도 0.35 → 0.29. 이웃 "색상 30도" → "OKLab 14" |
| `test_hero_lords_55.gd` | 고려 색 "임시 목록에 있음" → "임시 목록에 없음" |

## 6. main 대기 목록 (295 방침, 이 큐에서 더한 것 없음)
- (큐 69) `worldmap_main.gd:2521` 모병 결과 문장 "+100".
- (큐 70) 정탐 결과 1턴 뒤, 첩보 카드 상태 줄에 장수 이름, 디버그 공개가 정탐 확률을 바꾸는 것.
- (큐 71) 외교 카드 상태 줄에 사신 이름.
- (큐 72) 테크트리 기술 상세의 "남은 N턴"에 재상 속도 반영, 재상 후보 넓히기, 왼쪽 패널 재상 선택 상자에서 파견 중 장수 빼기.
- (큐 73) `_get_player_attack_block_reason`의 빈 성 허용(승인요청 309).
- (큐 74) AI 턴 요약 문장에 장수 명령 넣기, AI 첩보·외교에 장수 붙이기.

## 7. 시험과 검증
- 새 시험 `tests/scripts/test_faction_colors_62.gd` 10개 통과(CI 목록에 추가): 34키 값 일치, 13키 불변, 임시 표시 0, 47색 서로 다름, 2D 표 = 팔레트, 1,081쌍 가운데 8 미만은 두 예외뿐, 새 색 포함 쌍 최저 8.10, 이웃 119쌍 14 이상(최저 14.46), 회색과의 거리 기록.
- 전투 시험을 뺀 CI 시험 84개와 WorldMap3D 시험(`test_worldmap3d_*.gd` + 장면 불러오기 검사)을 합쳐 98개를 로컬에서 돌려 모두 통과했다. 4개씩 같이 돌릴 때 `test_worldmap_placement_a.gd`가 한 번 실패했는데, 여러 시험이 같은 저장 파일을 같이 써서 생긴 충돌이다. 단독으로 다시 돌려 130개 통과를 확인했다(CI는 하나씩 돌린다).
- CI 검증기 73개 모두 통과.
- 화면은 스크린샷 1장으로만 확인했다(시작 화면). 지역별로 가까이 본 것은 아니다.

## 8. 바뀐 파일
- `worldmap3d/maps/eastasia/map_config.json`(34색, 임시 표시)
- 새 파일: `scripts/worldmap/worldmap_faction_color_distance.gd`(+`.uid`, OKLab 거리 계산), `tools/faction_color_distance.py`(거리 표 출력), `tests/scripts/test_faction_colors_62.gd`(+`.uid`), `agent/evidence/faction_colors_62_20261208/worldmap_start_1920x1080.png`
- 기대값 바꾼 시험 4개(5절), `.github/workflows/verify-c-track.yml`(시험 1줄)
