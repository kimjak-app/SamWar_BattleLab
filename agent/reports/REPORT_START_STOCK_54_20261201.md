기준 화면: F6 새 게임 → 월드맵. 한성을 누르면 태수가 이순신이다. 아무 성의 창고를 열면 목재·철·말이 "씨앗 별 수 × 20"이다(한성 20·20·0, 평양 60·40·60, 전주 40·20·20).
합격 기준: 아래 시험 통과, CI 6 shard 초록, 39성 표. 최종 합격은 김작 F6.

# 큐 54 보고 — 한성 태수 이순신 + 목재·철·말 시작 창고 (2026-12-01, 클코드)

가지 `feature/start-stock-54-20261201` (바탕 main `31a3fd4`). 코드 커밋 `b78ad55`, 고정 검사기 재등록 `b8c38c2`. main에는 push하지 않았다.

## 0. 한 줄 결과
| 항목 | 결과 |
|---|---|
| A 한성 태수 = 이순신 | **됨** — 원본 → 생성기 → 런타임 파일. 주둔 5명 그대로 |
| B 목재·철·말 시작 창고 = 씨앗 × 20 | **됨** — `build_supply_resource_defaults` 한 곳. 비단은 넣지 않음 |
| 2-5 호출 순서 | **순서 문제 없음** — 새 게임에서 기본값이 먼저 들어간다(표 2) |
| 지시서에 없던 것 | **저장본 보호 한 줄**(3절) — `worldmap_main.gd` 불러오기 경로. 클코치 확인 필요 |
| 로컬 검사 | 검사기 73/73, Godot 시험 344/344(1개는 단독 재실행, 5절) |
| CI | **초록 6/6** — run 46583937159 |

## 1. 바꾼 것
| 파일 | 내용 |
|---|---|
| `data/heroes/source/placement_A_revised_20261128.json` | 한성 `"governor": "이순신"`, `"governor_decision": "이순신(김작 12-01 11:36, 큐 54)"` |
| `data/worldmap/placement_a_runtime.json` | 생성기로 다시 만듦. 한성 `governor_id: "yi_sun_sin"`, `governor_source: "이순신"`, `sources` 해시 1개 |
| `scripts/worldmap/economy_city/city_resource_service.gd` | `INITIAL_STRATEGIC_PER_RESOURCE_RATING := 20`, `START_STOCK_STRATEGIC_RESOURCE_IDS := ["wood", "iron", "horses"]`, 기본값 3개, `close_saved_start_stock()` |
| `scripts/worldmap/worldmap_main.gd` | 불러오기 경로 1줄(3절) |
| `tools/p1_exact_delta.py` | main 고정 검사기에 큐 54의 정확한 변경분(−1줄 +2줄) 등록, 체크포인트 `b78ad55` |
| `tests/scripts/test_worldmap_start_stock_54.gd`(+`.uid`) | 새 시험 26개 검사 |
| `tests/scripts/test_worldmap_placement_a.gd` | 한성 태수 기대값(2절) |
| `.github/workflows/verify-c-track.yml` | 새 시험을 마지막 목록 끝에 1줄 |

바꾸지 않은 것: 턴 수입 공식, 공성 연구 조건, 금·식량·병력·소금 값, 창고 상한, 출전 비용, 비단, `GOVERNOR_UNDECIDED_PREFIX` 처리 코드, 생성기.

## 2. 택한 해석 (지시서와 글자가 다른 곳)
1. **한성 태수 표기.** [사실] 원본에는 `governor_id`·`governor_source` 칸이 없다. `governor`(이름) 칸 하나이고, 생성기가 이름을 `placement_A_hero_ids_20261128.csv`에서 찾아 `governor_id`를 만들고 `governor_source`에는 그 이름을 그대로 쓴다. 지시서의 `governor_source: "이순신(김작 12-01 11:36)"`을 그대로 넣으면 이름 찾기가 실패한다. 생성기를 고치지 않는 쪽으로 했다: `governor`는 다른 38성과 같이 이름만, 결정 근거는 새 칸 `governor_decision`(생성기가 읽지 않음)에 적었다. 런타임 `governor_source`는 "이순신"이다. 지시서 글자 그대로가 필요하면 생성기에 칸 하나를 더 읽게 해야 한다.
2. **보고서 위치.** 지금까지는 `agent/REPORT_*.md`였는데 지시서가 `agent/reports/`라고 적어 그대로 새 폴더를 만들었다.
3. **기대값을 고친 기존 시험은 1곳.** `test_worldmap_placement_a.gd`의 "한성은 미정이라 main 값 유지" → "한성 태수 = yi_sun_sin"(이유: A). 미정 경로를 지키는 시험이 없어져서 새 시험 5번에 두었다(시험용 런타임 파일에서 평양을 "미정(시험)"으로 바꾸면 평양이 main 태수 `gwanggaeto`를 유지하고, 한성은 파일 값을 쓴다). **목재 0을 기대하던 기존 시험은 없었다**(344개 중 기대값 변경 0건).

## 3. 지시서에 없던 것 — 저장본 보호 (확인 요청)
- [사실] 저장은 도시 창고를 있는 키만 쓰고(`_serialize_worldmap_city_runtime_state`), 불러오기도 있는 키만 되살린다. 불러온 뒤 창고를 읽으면 `_ensure_city_supply_resource_defaults`가 돌아 **없는 키를 기본값으로 채운다.**
- 그래서 규칙 B만 넣으면, 목재·철·말 키가 없는 저장본(큐 54 전에 만든 저장 가운데 턴 수입이 한 번도 안 쓰인 성, 1턴 저장)을 불러올 때 그 성에 새 게임용 시작 창고가 들어간다. 지시서 2-B-4 "새 게임에서만 값이 들어간다"에 어긋난다.
- [사실] 확인: 보호 줄을 빼고 새 시험을 돌리면 `4. a save without the three keys (195 removed) loads with 0 / 0 / 0` 검사가 실패한다(한성·평양·상도·경주·사비·낙양 … 에 값이 들어감). 넣으면 통과.
- 고친 방법: 불러오기에서 저장된 창고를 되살릴 때 `close_saved_start_stock()`이 목재·철·말 키가 없으면 0으로 닫는다. 저장 당시 화면에 보이던 값(0)과 같다. 다른 키(쌀·보리·수산물·금·소금·비단)는 건드리지 않아 지금 동작 그대로다. 0 키를 지우는 우회가 아니다.
- 이 한 줄 때문에 `worldmap_main.gd` 고정 검사기가 걸렸고, 큐 39·41·46과 같은 방식으로 정확한 변경분을 `tools/p1_exact_delta.py`에 등록했다(커밋 `b8c38c2`).
- 반대로 "옛 저장에도 시작 창고를 주자"가 김작 뜻이면 `worldmap_main.gd`의 그 한 줄과 등록분만 되돌리면 된다.

## 4. 표 1 — 주인 있는 39성 (새 게임 실제 창고에서 읽음)
턴 = (300 − 시작 창고) ÷ (씨앗 × 10), 올림. 턴 수입은 큐 48 공식 그대로(연구·정책 보정 없음).

| # | 성 | id | 세력 | 씨앗 목재/철/말 | 시작 창고 목재/철/말 | 목재 300까지 턴 |
|---|---|---|---|---|---|---|
| 1 | 평양 | `pyeongyang` | `goguryeo` | 3 / 2 / 3 | 60 / 40 / 60 | 8 |
| 2 | 한성 | `hanseong` | `player` | 1 / 1 / 0 | 20 / 20 / 0 | 28 |
| 3 | 사비 | `sabi` | `baekje_faction` | 2 / 1 / 1 | 40 / 20 / 20 | 13 |
| 4 | 경주 | `gyeongju` | `silla` | 2 / 1 / 1 | 40 / 20 / 20 | 13 |
| 5 | 에도 | `edo` | `tokugawa` | 3 / 3 / 2 | 60 / 60 / 40 | 8 |
| 6 | 교토 | `kyoto` | `oda` | 2 / 1 / 0 | 40 / 20 / 0 | 13 |
| 7 | 오사카 | `osaka` | `toyotomi` | 2 / 1 / 0 | 40 / 20 / 0 | 13 |
| 8 | 큐슈 | `kyushu` | `kyushu_faction` | 2 / 1 / 0 | 40 / 20 / 0 | 13 |
| 9 | 업성 | `yecheng` | `wei` | 2 / 5 / 4 | 40 / 100 / 80 | 13 |
| 10 | 낙양 | `luoyang` | `chu` | 1 / 3 / 2 | 20 / 60 / 40 | 28 |
| 11 | 건업 | `jianye` | `wu` | 4 / 1 / 0 | 80 / 20 / 0 | 6 |
| 12 | 성도 | `chengdu` | `shu` | 4 / 2 / 1 | 80 / 40 / 20 | 6 |
| 13 | 상도 | `karakorum` | `mongol_faction` | 2 / 4 / 5 | 40 / 80 / 100 | 13 |
| 14 | 개성 | `gaeseong` | `player` | 1 / 1 / 0 | 20 / 20 / 0 | 28 |
| 15 | 국내성 | `gungnaeseong` | `goguryeo` | 1 / 2 / 1 | 20 / 40 / 20 | 28 |
| 16 | 전주 | `jeonju` | `hubaekje` | 2 / 1 / 1 | 40 / 20 / 20 | 13 |
| 17 | 철원 | `cheorwon` | `taebong` | 1 / 2 / 2 | 20 / 40 / 40 | 28 |
| 18 | 고령 | `goryeong` | `gaya` | 2 / 1 / 1 | 40 / 20 / 20 | 13 |
| 19 | 상경 용천부 | `sanggyeong_yongcheonbu` | `balhae` | 1 / 1 / 0 | 20 / 20 / 0 | 28 |
| 20 | 고후 | `kofu` | `takeda` | 1 / 2 / 2 | 20 / 40 / 40 | 28 |
| 21 | 에치고 | `echigo` | `uesugi` | 1 / 2 / 2 | 20 / 40 / 40 | 28 |
| 22 | 히로시마 | `hiroshima` | `mori` | 1 / 1 / 0 | 20 / 20 / 0 | 28 |
| 23 | 분고 후나이 | `bungo` | `mori` | 1 / 0 / 0 | 20 / 0 / 0 | 28 |
| 24 | 아이즈 | `aizu` | `date` | 2 / 1 / 1 | 40 / 20 / 20 | 13 |
| 25 | 오다와라 | `odawara` | `hojo` | 1 / 2 / 2 | 20 / 40 / 40 | 28 |
| 26 | 허창 | `xuchang` | `wei` | 1 / 1 / 1 | 20 / 20 / 20 | 28 |
| 27 | 농서 | `longxi` | `shu` | 1 / 2 / 1 | 20 / 40 / 20 | 28 |
| 28 | 강동 | `jiangdong` | `sun_jian` | 2 / 1 / 0 | 40 / 20 / 0 | 13 |
| 29 | 기주 | `jizhou` | `yuan_shao` | 2 / 1 / 1 | 40 / 20 / 20 | 13 |
| 30 | 복양 | `puyang` | `zhang_jiao` | 2 / 1 / 1 | 40 / 20 / 20 | 13 |
| 31 | 개봉 | `kaifeng` | `song` | 1 / 1 / 0 | 20 / 20 / 0 | 28 |
| 32 | 팽성 | `pengcheng` | `ming` | 2 / 1 / 0 | 40 / 20 / 0 | 13 |
| 33 | 대도 | `dadu` | `gongsun_zan` | 1 / 1 / 0 | 20 / 20 / 0 | 28 |
| 34 | 장안 | `changan` | `dong_zhuo` | 1 / 1 / 0 | 20 / 20 / 0 | 28 |
| 35 | 양양 | `xiangyang` | `liu_biao` | 1 / 2 / 2 | 20 / 40 / 40 | 28 |
| 36 | 양주 | `yangzhou` | `wuyue` | 2 / 1 / 0 | 40 / 20 / 0 | 13 |
| 37 | 허투알라 | `hetuala` | `qing` | 1 / 2 / 2 | 20 / 40 / 40 | 28 |
| 38 | 오르혼 | `orkhon` | `gokturk` | 1 / 2 / 2 | 20 / 40 / 40 | 28 |
| 39 | 라싸 | `lhasa` | `tibet` | 1 / 2 / 2 | 20 / 40 / 40 | 28 |

분포: 6턴 2성, 8턴 2성, 13턴 15성, 28턴 20성. 시작 창고가 없던 때(0에서 시작)보다 모든 성이 2턴씩 빠르다(씨앗×20 = 턴 수입 2번분). 빈 26성은 씨앗이 0이라 0/0/0이다.

## 5. 표 2 — 호출 순서 추적 (2-B-5)
새 게임 `_initialize_korea_mvp_new_game` (`worldmap_main.gd`):

| 순서 | 호출 | 도시 창고에 하는 일 |
|---|---|---|
| 1 | `_city_runtime_states.clear()` 뒤 13성을 `CITY_HUD_DATA`에서 복사 | `resource_stock` 없음(`CITY_HUD_DATA`에 그 칸이 없다) |
| 2 | `WorldMapPlacementA.apply_new_game` | 39성 주인·태수·주둔. 새 26성은 `_apply_start_stock`이 금·식량을 넣고 `resource_stock`을 **지운다** |
| 3 | `_ensure_worldmap_runtime_state_defaults` | `_player_state`만 만진다. 도시 창고는 안 만진다 |
| 4 | 39성마다 `_ensure_city_supply_resource_defaults` → `build_supply_resource_defaults` | **여기서 처음 키가 생긴다**: 쌀·보리·수산물·금·소금 + 목재·철·말 |
| 5 | `_rebuild_occupation_runtime_indexes_mvp` | 창고 안 만짐 |

- `ensure_city_storage_keys`를 부르는 곳은 셋이다. `get_city_storage`(읽기용 사본을 돌려줄 뿐 창고에 쓰지 않는다), `aggregate_city_stocks`(합계용), `_set_city_storage`(내부 교역 이송 때 9개 키를 쓴다. 그 전에 `_get_city_storage`가 4번과 같은 기본값을 먼저 넣는다).
- 9개 키를 모두 쓰는 또 한 곳은 턴 수입(`calculate_resource_delta`)인데 첫 턴 종료 때 돈다. 4번보다 뒤다.
- **결론: 새 게임에서 `wood: 0` 키가 기본값보다 먼저 생기는 경로는 없다. 순서를 고칠 것이 없었다.** 시험으로도 고정했다(39성의 런타임 창고에 창고 창을 열기 전부터 세 키가 있다).
- 빈 26성은 새 게임 때 런타임 상태가 없고, 처음 창고를 읽을 때 같은 함수로 채워진다(씨앗 0 → 0).
- 순서가 문제 되는 곳은 새 게임이 아니라 **불러오기**였다(3절).

## 6. 시험 결과 (원문)
- `[START_STOCK_54] checks=26 failures=[]`
  - 단위: 씨앗 목재2·철1·말0·비단3 → 40·20·0, 비단 키 없음(창고 0). `wood: 7` 유지, `wood: 0`(다 쓴 창고)도 유지.
  - 새 게임 경로: 한성 20/20/0, 평양 60/40/60, 상도 40/80/100, 전주 40/20/20, 안시성(빈 성) 0/0/0. 65성 전부 씨앗×20, 비단 0, 금·식량·소금은 전과 같음.
  - 한성 태수 `yi_sun_sin`, 주둔 5명 그대로, 163명 중복 없음.
  - 저장 → 불러오기: 한성 목재 123, 평양 말 0으로 바꾼 값이 그대로. 세 키를 뺀 저장본은 0/0/0.
- `[PLACEMENT_A] checks=130 failures=[]`, `[STRATEGIC_INCOME] checks=34 failures=[]`, `[STOCK_AUTHORITY_P0] checks=86 failures=[]`
- 정적 검사기(워크플로의 73개): 73/73 통과. `PLACEMENT RUNTIME PASS … byte-identical`.
- 로컬 전체(워크플로의 시험 230개 + pc20 판 114개 = 344개, Godot 4개 동시): 343 통과 + 1 재실행 통과.
  - `test_battle3d_facing_arrows`(pc20)가 4개 동시 실행 중 1번 실패(`yaw 3.14` 화살표 화면 위치). 단독으로 다시 돌리면 `[ARROWS] checks=15 failures=[]`(18×10·pc20 둘 다). 이번 변경은 전투 코드를 건드리지 않는다. [추정] 동시 실행 때의 카메라 회전 타이밍. CI에서는 통과했다.

## 7. CI
- `Verify C-track refactor` run **46583937159** (커밋 `b8c38c2`): shard 0~5 **6/6 success**. https://github.com/kimjak-app/SamWar_BattleLab/actions/runs/46583937159
- `Verify WorldMap3D`는 돌지 않았다(이 커밋은 그 워크플로의 경로 필터에 걸리는 파일을 바꾸지 않았다).
- 재실행은 하지 않았다.

## 8. 남은 것
- 김작 F6: 새 게임 → 한성 태수 이순신, 창고의 목재·철·말.
- 클코치 확인: 3절(저장본 보호), 2절 1번(`governor_source` 표기).
