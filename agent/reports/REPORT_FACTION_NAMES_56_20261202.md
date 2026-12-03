기준 화면: F6 → 새 게임 → 월드맵. 개성을 누르면 주인이 "고려"로 나온다. 전주는 "후백제", 철원은 "태봉", 히로시마는 "모리"다. 영문 id가 화면에 보이는 곳이 0이다.
합격 기준: 아래 시험 통과, CI 6 shard 초록, 표 2개. 최종 합격은 김작 F6.

# 큐 56 보고 — 세력 한글 이름 표시, 이름 원천 한 곳 (2026-12-03, 클코드)

가지 `feature/faction-names-56-20261202` (바탕 main `25c3e55`). 코드 커밋 `57938dc`, 재고정 `5462143`, 승인 229 이름 반영 `6493dbc`. main에는 push하지 않았다.
지시서: `agent/ORDER_FACTION_NAMES_56_20261202.md` (주문 가지 `4f504dc`).

## 0. 한 줄 결과
| 항목 | 결과 |
|---|---|
| 이름 원천 한 곳 | **됨** — `data/worldmap/placement_a_runtime.json`의 `faction_names` (35개). 배치 원본의 `"faction": "한글 (\`id\`)"`에서 생성기가 뽑는다 |
| 화면이 그 한 곳만 읽기 | **됨** — 읽는 곳 3개(표 2)가 모두 `WorldMapFactionNames.label()`을 부른다. 자기 표 2개는 지웠다 |
| 이름 없는 세력 | **조용히 id로 돌아가지 않는다** — 생성기 실패, 새 게임 멈춤, 화면은 "이름 없는 세력" + 오류 기록(2절) |
| 기존 13세력 | **한글로 바뀜** — 승인 229(클코치 12-03 17:25): 35개 모두 배치 원본 이름. 괄호 없이 `조선`·`위`·`초` |
| 바꾸지 않은 것 | 세력 id, 세력색, 창 배치, 수도 목록, AI 턴 순서 — 그대로 |
| `worldmap_main.gd` | **1줄** — p1 exact-delta 체크포인트 `FACTION_NAMES56` (`57938dc`) |
| 로컬 검사 | CI 검사기 73개 통과. Godot 시험 346회(기본 판 232 + pc20 114, 4개 병렬) 통과 — 첫 실행 실패 2건은 4절 |
| CI | **초록** — `Verify C-track refactor` run 47076176068 (커밋 `6493dbc`) 6/6. CI 로그: `[FACTION_NAMES_56] checks=22 failures=[]`, `PLACEMENT A RUNTIME PASS … 35 faction names`. `Verify WorldMap3D`는 대상 경로(worldmap3d 등)를 바꾸지 않아 돌지 않았다 |

## 1. 표 1 — 세력 35개의 id와 한글 이름
새 게임에서 성을 가진 세력 전부다. 시험이 화면 문자열과 이 표를 비교한다(시험의 표는 손으로 적은 것이고 runtime 파일을 되읽지 않는다).

| # | id | 화면 이름 | 구분 | 전 화면 값 |
|---|---|---|---|---|
| 1 | `player` | 조선 | 기존 13 | `PLAYER` · 원본 글 `플레이어(한성)` → 229 답으로 괄호 뺌 |
| 2 | `goguryeo` | 고구려 | 기존 13 | `GOGURYEO` |
| 3 | `baekje_faction` | 백제 | 기존 13 | `BAEKJE` |
| 4 | `silla` | 신라 | 기존 13 | `SILLA` |
| 5 | `chu` | 초 | 기존 13 | `CHU` · 원본 글 `초(항우)` → 229 답으로 괄호 뺌 |
| 6 | `wei` | 위 | 기존 13 | `WEI` · 원본 글 `위(업성)` → 229 답으로 괄호 뺌 |
| 7 | `shu` | 촉 | 기존 13 | `SHU` |
| 8 | `wu` | 오 | 기존 13 | `WU` |
| 9 | `oda` | 오다 | 기존 13 | `ODA` |
| 10 | `toyotomi` | 도요토미 | 기존 13 | `TOYOTOMI` |
| 11 | `kyushu_faction` | 큐슈 | 기존 13 | `KYUSHU` |
| 12 | `tokugawa` | 도쿠가와 | 기존 13 | `TOKUGAWA` |
| 13 | `mongol_faction` | 몽골 | 기존 13 | `MONGOL` |
| 14 | `balhae` | 발해 | 새 22 | `balhae` (id 그대로) |
| 15 | `date` | 다테 | 새 22 | `date` (id 그대로) |
| 16 | `dong_zhuo` | 동탁 | 새 22 | `dong_zhuo` (id 그대로) |
| 17 | `gaya` | 가야 | 새 22 | `gaya` (id 그대로) |
| 18 | `gokturk` | 돌궐 | 새 22 | `gokturk` (id 그대로) |
| 19 | `gongsun_zan` | 공손찬 | 새 22 | `gongsun_zan` (id 그대로) |
| 20 | `goryeo` | 고려 | 새 22 | `goryeo` (id 그대로) |
| 21 | `hojo` | 호조 | 새 22 | `hojo` (id 그대로) |
| 22 | `hubaekje` | 후백제 | 새 22 | `hubaekje` (id 그대로) |
| 23 | `liu_biao` | 유표 | 새 22 | `liu_biao` (id 그대로) |
| 24 | `ming` | 명 | 새 22 | `ming` (id 그대로) |
| 25 | `mori` | 모리 | 새 22 | `mori` (id 그대로) |
| 26 | `qing` | 청 | 새 22 | `qing` (id 그대로) |
| 27 | `song` | 송 | 새 22 | `song` (id 그대로) |
| 28 | `sun_jian` | 손견 | 새 22 | `sun_jian` (id 그대로) |
| 29 | `taebong` | 태봉 | 새 22 | `taebong` (id 그대로) |
| 30 | `takeda` | 다케다 | 새 22 | `takeda` (id 그대로) |
| 31 | `tibet` | 토번 | 새 22 | `tibet` (id 그대로) |
| 32 | `uesugi` | 우에스기 | 새 22 | `uesugi` (id 그대로) |
| 33 | `wuyue` | 오월 | 새 22 | `wuyue` (id 그대로) |
| 34 | `yuan_shao` | 원소 | 새 22 | `yuan_shao` (id 그대로) |
| 35 | `zhang_jiao` | 장각 | 새 22 | `zhang_jiao` (id 그대로) |

- 고려는 배치 원본에 이미 `고려 (\`goryeo\`)`로 있었다(큐 55). 원본에 추가한 것은 없다.
- 기존 13세력의 전 화면 값은 영문 대문자였다(월드맵 `FACTION_LABELS`). 전투 제목만 4개가 한글이었다(`조선`·`고구려`·`신라`·`백제`). 지시서 1절 2의 "한글 이름이 이미 있는 것"과 달라서 승인요청 229를 올렸다(3절).

## 2. 표 2 — 이름을 읽는 화면 (파일·함수)
이름은 `scripts/worldmap/worldmap_faction_names.gd`의 `WorldMapFactionNames.label(faction_id)` 하나로 나온다. 이 함수는 runtime 파일의 `faction_names`만 읽는다.

| 읽는 곳 | 파일 · 함수 | 이 함수를 거쳐 글자가 나오는 화면 |
|---|---|---|
| 월드맵 공통 | `scripts/worldmap/worldmap_main.gd` · `_format_faction_label` (1줄 변경) | 외교 창(소유 세력, 외교 실행 제목, 외교 결과), 첩보 창(선택 도시, 이간질 대상 ↔ 상대, 발각·결과 줄), 적 전략 줄, 적 행동·전쟁 기록, 전투 결과 글(소유권 A → B), 멸망 알림, 승패 화면, 플레이어 국가 줄, 요청 목록(HUD 연결) |
| 도시 정보창(2D·3D 공용) | `scripts/worldmap_city_info_panel_base.gd` · `_format_faction_label` | "세력: …" 줄, 첩보 기록의 "관측 당시 … 소속" |
| 전투 화면 제목 | `scripts/game_session.gd` · `get_battle_faction_display_name` | 전투 맥락의 공격 세력·수비 세력 이름(`battle_context_service.gd` 151·152행) |

`_format_faction_label`을 부르는 다른 파일(직접 표를 갖지 않고 위 함수로 간다): `actions/diplomacy_presentation_helper.gd`, `actions/spy_presentation_helper.gd`, `battle/battle_result_service.gd`, `military/enemy_warfare_service.gd`, `t03/t03_battle_presentation_controller.gd`, `ui/worldmap_hud_connect_presenter.gd`.

지운 표:
- `worldmap_city_info_panel_base.gd`의 `FACTION_LABELS`(13개 영문 대문자 사본).
- `game_session.gd`의 `BATTLE_FACTION_DISPLAY_NAMES`(4개).

남긴 것과 이유:
- `worldmap_main.gd`의 `FACTION_LABELS` 상수(13개)는 남겼다. 화면 글자에는 더 쓰지 않는다. 적 턴 순서가 "이 표에 든 세력 먼저, 나머지 다음"으로 돌기 때문에(`_get_enemy_faction_ids_for_turn_mvp`) 지우면 턴 순서가 바뀐다. 기존 시험 2개(`test_worldmap_placement_a.gd`, `test_worldmap_hud_connect_3d.gd`)도 이 표를 "기존 13세력 목록"으로 쓴다. 새 시험이 턴 순서가 그대로인지 확인한다.
- `diplomacy_presentation_helper.gd`의 `_format_last_tribute_summary`는 아직 옛 표를 직접 읽는다. 이 파일은 고정 검사기 2개(`validate_worldmap_diplomacy_controller_extraction.py`, `validate_worldmap_trade_controller_extraction.py`)가 글자 단위로 묶고 있어서 고치지 않았다. 이 줄은 화면에 나오지 않는다: `last_tribute_result`를 쓰는 코드가 저장소에 없다(빈 값으로 초기화만 한다). 새 시험이 "쓰는 곳 없음, 결과 빈 문자열"을 확인한다. 고정을 풀고 지우려면 따로 지시가 필요하다.

이름이 없을 때:
1. 생성기(`tools/make_placement_a_runtime.py`): 세력 글이 `한글 (\`id\`)` 꼴이 아니거나, id가 `faction_id`와 다르거나, 이름이 id 모양(영문·숫자·밑줄만)이거나, 한 id에 이름이 둘이면 오류를 내고 파일을 쓰지 않는다.
2. 검사기(`tools/validate_placement_a_runtime.py`, CI): `faction_names`가 주인 세력 전부를 한글로 이름 짓는지, 생성기가 이름 없는 세력을 거부하는지 확인한다.
3. 게임(`WorldMapPlacementA.load_placement`): 주인 세력에 이름이 없으면 배치 자료 오류다. 기존 오류와 같이 새 게임이 전체 화면 오류로 멈춘다.
4. 화면(`WorldMapFactionNames.label`): 표에 없는 id는 "이름 없는 세력"으로 보이고 `[FACTION_NAME_MISSING]` 오류가 한 번 찍힌다. id는 내보내지 않는다.

## 3. 판단한 것과 클코치 확인
1. **지시서 전제와 다른 사실(승인요청 229, 답 12-03 17:25).** 지시서 1절 2는 기존 13세력에 한글 이름이 이미 있다고 봤지만 실제 화면 값은 영문 대문자였다. 답: 35개 모두 배치 원본의 한글 이름을 쓴다. 화면 이름에는 괄호를 넣지 않는다 — 플레이어 세력 "조선", `위(업성)` → "위", `초(항우)` → "초". 배치 원본의 `faction` 글 4곳(한성·낙양 각 1, 업성·허창)을 고치고 생성기를 다시 돌렸다(`6493dbc`).
2. **원천의 위치.** `placement_a_runtime.json`의 `faction_names`로 했다. 이유: 게임이 이미 읽는 단 하나의 생성 파일이고, 원본과 바이트 일치 검사(`--check`)가 CI에 있어서 손으로 고친 이름이 들어갈 수 없다. `map_config.json`은 3D 지도 폴더 자료라 2D 정보창·전투 제목이 읽기에 맞지 않았다.
3. **`rule_data_eastasia.json`의 `name_ko`**(기존 13개, `플레이어(한성)` 등)는 손대지 않았다. 화면이 읽지 않는 지도 참고 자료다. 이름이 두 곳에 적혀 있는 셈이니 정리할지는 클코치가 정하면 된다.
4. **전투 제목의 플레이어 이름**은 전에도 "조선"이었다. 월드맵의 `PLAYER`가 "조선"으로 맞춰졌다.
5. **이름 없는 세력의 화면 글자**를 "이름 없는 세력"으로 정했다(지시서에 문구 없음). 정상 자료에서는 나오지 않는다. 시험에서 쓰는 가짜 세력 id가 있는 기존 시험은 영향이 없었다(전체 시험 통과).
6. **고정 파일 한 줄**(`_format_last_tribute_summary`)은 2절에 적은 대로 두었다. 화면에 나오지 않는다.
7. 번호 정정: 승인요청을 처음에 228로 올렸는데 같은 때 올라온 클코치 228과 겹쳐 229로 바꿨다.

## 4. 시험
새 시험 `tests/scripts/test_faction_names_56.gd` (실제 `WorldMap.tscn`, 새 게임, F6 경로): `[FACTION_NAMES_56] checks=22 failures=[]`

| 지시서 시험 | 확인한 것 |
|---|---|
| 1. 35개 모두 한글 이름, id 모양 0개 | 새 게임에서 성을 가진 세력 35개. 모두 표에 이름이 있고 `^[a-z_]+$`도 ASCII 전용도 아니다. 표가 손으로 적은 35개와 같다 |
| 2. 화면 문자열 | 개성 정보창 "세력: 고려", 전주 "세력: 후백제", 히로시마 "세력: 모리". 주인 있는 39성을 하나씩 골라 정보창이 "세력: 이름"인지, 보이는 글자(Label·Button·RichTextLabel) 어디에도 그 성 주인의 id가 낱말로 없는지 확인. 외교 "소유 세력 / 고려", 첩보 "개성 · 고려", 전투 제목 이름 35개 |
| 3. 음성 시험 | runtime 사본에서 `goryeo` 이름을 지우면: 시험 1의 검사 함수가 실패를 돌려준다, `load_placement`가 오류(새 게임 멈춤)다, 화면 글자는 "이름 없는 세력"이고 `goryeo`가 아니다. 사본을 치우면 다시 "고려"다 |
| 4. 기존 시험 | CI 6 shard 초록(run 47076176068). 로컬 346회 중 첫 실행 실패 2건: ① 새 시험 — 전체 실행 도중에 승인 229의 이름 값을 바꿔서 난 실패. 반영 뒤 통과(22/22). ② `test_battle3d_facing_arrows`(pc20) — 기존 흔들림. 단독 5회 실행에서 이 가지 4통과 1실패, 기준 커밋 `25c3e55`도 4통과 1실패로 같다(큐 54·55 보고의 같은 시험). 전투 코드는 건드리지 않았다. 이름과 관계있는 시험은 이름 반영 뒤 다시 돌렸다: PLACEMENT_A 130, HERO_LORDS_55 61, SPY_INTEL_P3 48, START_STOCK_54 26, HUD_CONNECT_3D 70, HERO_REG119 41, 모두 failures=[]. CI 목록 밖 검사기 39개는 큐 55 때와 결과가 같다(기존 실패 8개 그대로) |

기대값을 바꾼 기존 시험: `tests/scripts/test_worldmap_spy_intel_p3.gd` 1줄. 정보창의 옛 표(`PanelBase.FACTION_LABELS`)를 직접 읽던 기대값을 `WorldMapFactionNames.label()`로 바꿨다(그 표를 지웠기 때문이다). 확인하는 내용(관측 당시 주인 이름이 기록 줄에 나온다)은 같다.

## 5. 바뀐 파일
| 파일 | 내용 |
|---|---|
| `tools/make_placement_a_runtime.py` | `faction_names` 생성과 검사 |
| `data/worldmap/placement_a_runtime.json` | `faction_names` 35개 추가(생성물). 성 자료는 그대로 |
| `scripts/worldmap/worldmap_faction_names.gd` (+`.uid`) | 새 파일. 이름을 읽는 한 곳 |
| `scripts/worldmap/worldmap_placement_a.gd` | 이름 없는 주인 세력 = 자료 오류 |
| `scripts/worldmap/worldmap_main.gd` | `_format_faction_label` 1줄 |
| `scripts/worldmap_city_info_panel_base.gd` | 자기 표 삭제, 같은 함수 사용 |
| `scripts/game_session.gd` | 자기 표 삭제, 같은 함수 사용 |
| `tools/validate_placement_a_runtime.py` | 이름 표 검사 2개 추가 |
| `tools/p1_exact_delta.py` | `FACTION_NAMES56` 체크포인트(1줄 delta) |
| `tests/scripts/test_faction_names_56.gd` (+`.uid`), `.github/workflows/verify-c-track.yml` | 새 시험과 CI 목록 1줄 |
| `tests/scripts/test_worldmap_spy_intel_p3.gd` | 기대값 1줄(4절) |
| `data/heroes/source/placement_A_revised_20261128.json` | `faction` 글 4곳: `조선`, `위`(2곳), `초` (승인 229) |


## 6. 남은 것
- 김작 F6: 개성·전주·철원·히로시마 주인 이름, 외교·첩보 창의 세력 이름.
- 옛 저장(배치 A 이전)도 같은 표를 읽는다. 옛 13세력은 모두 표에 있다.
- 큐 57·58에서 새 세력이 생기면 배치 원본의 `faction` 글에 한글 이름을 적어야 한다. 빠지면 생성기가 멈춘다.
