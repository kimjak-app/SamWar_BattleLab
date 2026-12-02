기준 화면: F6 → 새 게임 → 월드맵. 개성의 주인은 고려(`goryeo`), 태수는 왕건이고 왕건 초상이 보인다. 전주 태수 견훤, 철원 궁예, 강동 손견, 기주 원소, 장안 동탁, 복양 장각. 한성 주둔 6명에 고경명이 있다. 조선(플레이어)의 성은 한성 하나다. 허창에 사마의가 있다.
합격 기준: 아래 시험 통과, CI 6 shard 초록, 표 3개. 최종 합격은 김작 F6.

# 큐 55 보고 — 새 군주 15명 + 서희 등록, 초상 연결, 고려 신설과 배치 (2026-12-02, 클코드)

가지 `feature/hero-lords-55-20261201` (바탕 main `ad85880`). 코드 커밋 `7cc5ecf`. main에는 push하지 않았다.
지시서: `agent/ORDER_HERO_LORDS_55_20261201.md` (주문 가지 `5215dc7`).

## 0. 한 줄 결과
| 항목 | 결과 |
|---|---|
| 16명 등록 | **됨** — 등록 179명(163 + 16). 큐 119와 같은 도구 경로. 모두 `stats_approved: false` |
| 고유 특기 | **새 effect_type 0개** — 16개 모두 기존 163명이 쓰는 종류이고 전투 해석기에 연결돼 있다 |
| 초상 16장 | **됨** — 512×512 RGB, 최대 453 KB, 합계 6.6 MB. 2K 원본은 저장소에 없다 |
| 배치 9성 | **됨** — 표 2. 주둔 173명(163 + 10), 중복 0 |
| 조선 1성 / 고려 1성 | **됨** — `player`는 한성만, `goryeo`는 개성만 |
| 6명 상한 예외 | **됨** — 기본 5, 예외 4성(전주·철원·개성·한성)만 6. 데이터 한 곳(3절) |
| 미배치 6명 | **됨** — 마등·마초·유방·한신·장량·소하는 등록만, 어느 성에도 없다. 엔진이 그대로 허용한다 |
| `worldmap_main.gd` | **0줄** — p1 exact-delta 재고정 없음 |
| 로컬 검사 | CI 검사기 통과, Godot 시험 345/345(3건은 5절) |
| CI | **초록** — `Verify C-track refactor` run 46897866676 (커밋 `7cc5ecf`) 6/6, `Verify WorldMap3D` run 46897866865 초록 |

## 1. 표 1 — 16명 (능력치는 지휘/무력/지력/정치)
| 이름 | hero_id | 등급 | 능력치 | 병종 | 역할 | 육/수 보정 | 충성 | 고유 특기 (effect_type, 사거리/반경/위력/기세/지속) | 초상 파일 | 배치 |
|---|---|---|---|---|---|---|---|---|---|---|
| 손견 | sun_jian | A | 92/93/74/72 | 기병 | 돌격/지휘 | 1.15/1.05 | 100 | 강동맹호 (charge_damage, 3/0/92/3/0) | `china/china_sun_jian.png` | 강동(태수) |
| 손권 | sun_quan | A | 84/70/86/94 | 보병 | 지휘/지원 | 1.0/1.15 | 100 | 수성지주 (team_support, 0/2/0/3/2) | `china/china_sun_quan.png` | 강동 |
| 원소 | yuan_shao | A | 88/72/76/82 | 기병 | 지휘/지원 | 1.05/0.75 | 100 | 사세삼공 (team_buff, 0/2/0/3/2) | `china/china_yuan_shao.png` | 기주(태수) |
| 동탁 | dong_zhuo | A | 86/88/70/40 | 기병 | 돌격/지휘 | 1.15/0.7 | 100 | 서량폭군 (fear_aoe, 0/2/0/3/1) | `china/china_dong_zhuo.png` | 장안(태수) |
| 장각 | zhang_jiao | A | 82/40/92/80 | 궁병 | 책략/지원 | 0.9/0.7 | 100 | 태평도 (rally_restore, 3/2/0/3/2) | `china/china_zhang_jiao.png` | 복양(태수) |
| 사마의 | sima_yi | S | 98/60/99/94 | 궁병 | 책략/지휘 | 1.0/0.8 | 90 | 견벽청야 (team_guard, 0/3/0/4/3) | `china/china_sima_yi.png` | 허창 |
| 마등 | ma_teng | A | 84/82/62/66 | 기병 | 지휘/돌격 | 1.15/0.65 | 100 | 서량철기 (mounted_team_buff, 0/2/0/3/2) | `china/china_ma_teng.png` | 없음(큐 56) |
| 마초 | ma_chao | **S** | **92**/97/56/42 | 기병 | 돌격/선봉 | 1.2/0.65 | 95 | 금마초 (charge_line, 4/0/**98**/3/0) | `china/china_ma_chao.png` | 없음(큐 56) |
| 유방 | liu_bang | S | 88/68/82/95 | 보병 | 지휘/지원 | 1.05/0.8 | 100 | 선입관중 (team_action_buff, 0/3/0/4/2) | `china/china_liu_bang.png` | 없음(큐 56) |
| 한신 | han_xin | S | 100/86/95/70 | 보병 | 지휘/책략 | 1.15/0.9 | 92 | 십면매복 (encirclement_debuff, 5/3/0/4/2) | `china/china_han_xin.png` | 없음(큐 56) |
| 장량 | zhang_liang | S | 75/38/100/94 | 궁병 | 책략/지원 | 0.85/0.75 | 98 | 사면초가 (aoe_debuff, 5/3/0/4/2) | `china/china_zhang_liang.png` | 없음(큐 56) |
| 소하 | xiao_he | A | 62/30/90/100 | 보병 | 지원/책략 | 0.8/0.75 | 100 | 관중보급 (team_logistics, 0/3/0/3/2) | `china/china_xiao_he.png` | 없음(큐 56) |
| 견훤 | gyeon_hwon | A | 90/88/76/70 | 기병 | 지휘/돌격 | 1.15/0.9 | 100 | 공산대첩 (charge_aoe, 4/1/90/3/0) | `korea/korea_gyeon_hwon.png` | 전주(태수) |
| 궁예 | gung_ye | A | 86/84/82/58 | 보병 | 지휘/책략 | 1.05/0.85 | 100 | 관심법 (prediction_debuff, 4/0/0/3/2) | `korea/korea_gung_ye.png` | 철원(태수) |
| 왕건 | wang_geon | S | 90/80/86/92 | 기병 | 지휘/지원 | 1.05/1.1 | 100 | 삼한일통 (team_morale, 0/3/0/4/2) | `korea/korea_wang_geon.png` | 개성(태수) |
| 서희 | seo_hui | A | 82/48/97/96 | 궁병 | 책략/지원 | 0.85/0.8 | 99 | 강동6주 (command_debuff, 4/0/0/2/2) | `korea/korea_seo_hui.png` | 개성 |

- 초상 경로는 모두 `assets/heroes/portraits/` 아래다. 원본은 김작 PC의 `EASTWAR_장수초상화/국가별_최종초상화/한국·중국`(1536×2048)에서 읽어 가운데 1536×1536을 잘라 줄였다.
- 값의 출처: 15명은 Drive 212 3·4절(= 220 최종), 마초는 Drive 222, 서희는 `roster_245_20261128.json` 그대로다.
- 강감찬의 특기 유형은 `trap_aoe`, 왕건은 `team_morale`이다. **겹치지 않는다.**
- 비워 둔 값: 15명의 한자(`hanja`)와 소개글(`description`). 출처(212·220)에 없어서 만들지 않았다. 서희는 roster 값이 들어 있다.
- 세력 4필드(`faction_id` 등)는 큐 119와 같이 빈 값이다. 세력은 주둔한 성의 주인이 정한다.

### 등록 경로
- 원본 추가(`data/heroes/source/`, 기존 `roster_245`는 그대로):
  - `roster_lords_16_20261201.json` — 16명 기록. 기록마다 `stats_approved: false`.
  - `hero_portrait_candidates_lords_16_20261201.csv` — id 순서, 초상 원본 파일, `placement` 열(`none` = 미배치 6명).
  - `portrait_map_lords_16_20261201.csv` — 초상 결과 대응표. `drive_id` 열은 비어 있다(로컬 동기화 폴더에서 읽어 파일별 Drive ID를 알 수 없다).
- `tools/convert_hero_workbook.py --roster-json … --ids-csv … --portrait-map …`로 4개 JSON과 `HeroDefinitionRegistry`에 덧붙였다. 손으로 고친 생성 JSON은 없다. 두 번째 실행은 "already has"로 거부된다.
- 도구에 더한 것 2가지:
  - ids CSV의 `placement = none`인 장수는 성 없이 등록한다(성 3필드와 `placement_id`가 빈 값). 표에 성이 있는데 `none`이면 오류다.
  - 기록에 `stats_approved`가 있으면 그 값을 쓴다. 없으면 예전 규칙(검토 문구에 "초안"이 있으면 false) 그대로다.
- `scripts/worldmap/hero_design_data_registry.gd`의 `EXPECTED_HERO_COUNT` 163 → 179.

## 2. 표 2 — 바뀐 성 9곳 (주인 / 태수 / 주둔)
| 성 | 전 (`ad85880`) | 후 |
|---|---|---|
| 개성 | `player` / 척준경 / 척준경·고경명·강감찬·최영·윤관 (5) | `goryeo` / 왕건 / 왕건·강감찬·최영·윤관·척준경·서희 (6) |
| 한성 | `player` / 이순신 / 이순신·정도전·권율·곽재우·김덕령 (5) | `player` / 이순신 / 이순신·정도전·권율·곽재우·김덕령·고경명 (6) |
| 전주 | `hubaekje` / 최승우 / 최승우·금강·공직·상귀·지점 (5) | `hubaekje` / 견훤 / 견훤·최승우·금강·공직·상귀·지점 (6) |
| 철원 | `taebong` / 복지겸 / 복지겸·이흔암·윤신달·종간·환선길 (5) | `taebong` / 궁예 / 궁예·복지겸·이흔암·윤신달·종간·환선길 (6) |
| 강동 | `sun_jian` / 정보 / 정보·손정·조절 (3) | `sun_jian` / 손견 / 손견·손권·정보·손정·조절 (5) |
| 기주 | `yuan_shao` / 심배 / 심배·원담·곽도 (3) | `yuan_shao` / 원소 / 원소·심배·원담·곽도 (4) |
| 장안 | `dong_zhuo` / 서영 / 서영·장제·우보·번조 (4) | `dong_zhuo` / 동탁 / 동탁·서영·장제·우보·번조 (5) |
| 복양 | `zhang_jiao` / 파재 / 파재·장만성·한충 (3) | `zhang_jiao` / 장각 / 장각·파재·장만성·한충 (4) |
| 허창 | `wei` / 조인 / 조인·하후연·전위 (3) | `wei` / 조인 / 조인·하후연·전위·사마의 (4) |

- 원본 `placement_A_revised_20261128.json`과 `placement_A_hero_ids_20261128.csv`를 고치고 생성기로 `data/worldmap/placement_a_runtime.json`을 다시 만들었다.
- 개성의 금·식량·병력은 큐 47 소성 값 그대로다(병력 120, 금 300, 식량 270).
- 플레이어 보유 장수는 한성 6명뿐이다. 척준경은 고려 소속이 된다(런타임 세력 `goryeo`).
- 세력 수 34 → 35, 수도 없는 세력 30 → 31, 새 세력 21 → 22.

## 3. 판단한 것과 클코치 확인이 필요한 것
1. **5명 상한(지시서 3절).** 지금 코드에는 5명 상한을 강제하는 검사기·생성기가 없었다(배치 원본이 전부 5명 이하였을 뿐이다). 그래서 "끄거나 올리는" 대신 규칙을 새로 넣었다.
   - 데이터 한 곳: 배치 원본의 `garrison_cap` = `{default: 5, exceptions: {전주: 6, 철원: 6, 개성: 6, 한성: 6}}`.
   - 생성기(`make_placement_a_runtime.py`)가 성마다 검사하고 runtime 파일에 성 id로 옮긴다. 게임(`WorldMapPlacementA.load_placement`)도 불러올 때 다시 검사한다. 넘으면 기존 배치 오류와 같이 새 게임이 멈춘다.
   - 시험: 예외가 아닌 강동에 6번째 장수를 넣으면 오류가 난다.
   - 이 상한은 **시작 배치 자료**에만 건다. 게임 중 장수 이동에는 걸지 않았다(지금도 걸려 있지 않다).
2. **세력 이름 "고려".** 엔진에는 새 세력의 한글 이름 표가 없다. 기존 새 세력 21개(`hubaekje` 등)도 화면 라벨이 id 그대로다(`FACTION_LABELS.get(id, id)`, 코드로 확인. 화면 캡처로는 확인하지 않았다). 그래서 개성 주인은 화면에 `goryeo`로 나온다. 이름 "고려"는 배치 원본의 `faction: "고려 (`goryeo`)"`에만 있다. 한글 이름 표를 만드는 일은 `worldmap_main.gd`를 건드려서 이번에 하지 않았다. 필요하면 큐로 주세요.
3. **수도.** 기존 규칙(새 세력의 거점은 `capital: false`, `home_city: "…(신규 세력)"`)을 따랐다. 개성은 수도 목록에 들어가지 않고, 수도는 한성·경주·오사카·낙양 4곳 그대로다.
4. **세력색.** `make_faction_palette_temp.py`로 `goryeo` = `#CF42C3`(임시색 목록에 등록). 이웃 세력과 색상 차 30도 이상 규칙을 지킨다.
5. **전투 인원.** 한 편 5명 상한(`INVASION_BATTLE_MAX_HEROES_PER_SIDE`)은 그대로다. 6명 성도 전투에는 5명까지 나간다.
6. **옛 저장.** 배치 표시가 없는 옛 저장은 예전처럼 옛 배치로 열린다. **큐 55 전에 만든 배치 A 저장**은 저장된 주인·주둔을 그대로 쓴다. 개성은 조선 것으로 남는다. 코드상으로는 새 10명이 그 저장에 없어서 시더가 정의의 성에 넣게 된다(왕건·서희가 조선 소유 개성에 들어가 플레이어 장수가 된다). **이 경우는 시험하지 않았다.** 막아야 하면 알려 주세요.

## 4. 컷인
- 컷인 초상(`assets/ui/cutin/portraits/`)은 5명분만 있고, 16명은 없다. 컷인 등록 JSON(`data/cutin`)에도 없다.
- 지금 코드의 처리(코드로 확인):
  - 2D 전투: `KoreaMvpHeroCutinRegistry.find_entry`가 빈 값을 주면 공용 그림 `unique_skill_ready_icon.png`로 정지 토스트를 띄운다. 오류는 없다.
  - 3D 전투: `battle3d_scenario_shell.gd`가 같은 공용 그림으로 정지 토스트를 띄운다.
  - 영상 컷인도 없으면 조용히 건너뛴다.
- 기존 119명과 같은 경로라서 새 그림을 만들지 않았고 승인요청도 없다. 16명으로 직접 전투를 돌려 보지는 않았다. 근거 시험은 `test_hero_cutin_registry_fallback_parity.gd`(등록 없는 장수 전원에게 대체 그림)다.

## 5. 표 3 — 기대값을 바꾼 기존 시험·검사기
| 파일 | 바꾼 것 | 이유 |
|---|---|---|
| `tests/scripts/test_hero_register_119.gd` | 등록 163 → 179, 주둔 163 → 173 | 16명 등록, 10명 배치 |
| `tests/scripts/test_worldmap_placement_a.gd` | 세력 34 → 35, 주둔 163 → 173, 새 세력 21 → 22, 수도 없는 세력 30 → 31. 47-4의 "한 턴 뒤 플레이어 성 창고 변화"를 개성 → 한성 | 고려 신설, 개성이 조선 것이 아님 |
| `tests/scripts/test_worldmap_start_stock_54.gd` | 한성 주둔 5명 → 6명(고경명), 주둔 163 → 173 | 고경명 이동 |
| `tests/scripts/test_worldmap_faction_palette.gd` | 세력 34 → 35 | 고려 |
| `tests/scripts/test_worldmap_trade_p2.gd` | 5번: 개성이 처음엔 고려 것임을 확인하고, 그 경우에만 시험 안에서 개성을 플레이어에게 준 뒤 되돌린다 | 조선 2성 → 1성 |
| `tools/worldmap_capture.gd` | 태수 있는 자기 성 개성 → 한성 | 같음 |
| `tools/validate_hero_design_registry.py` | 179명, 병종 77/56/33/4/9, 기세 1:2·2:42·3:112·4:23 | 16명(보병 5, 기병 7, 궁병 4 / 기세 2:1·3:10·4:5) |
| `tools/validate_hero_five_unit_assignment.py` | 덧붙인 분포 63/44/22/0/6 | 같음 |
| `tools/validate_t06_t07_playable_transaction.py` | 덧붙인 기세 분포 1:1·2:33·3:89·4:12 | 같음 |
| `tools/validate_imjin_d0_d1_worldmap_hero_integration.py`, `validate_five_unit_type_damage_auto_battle_and_skill_parity.py` | 163 → 179 | 같음 |

새 시험: `tests/scripts/test_hero_lords_55.gd` (C-track 등록) — `[HERO_LORDS_55] checks=61 failures=[]`. 표 1의 숫자는 시험 안에 따로 적어 넣어 비교한다(도구가 읽은 원본을 되읽지 않는다).

### 로컬 전체
- Godot 시험 345회(기본 판 231 + pc20 114, 4개 병렬): 첫 실행에서 3건 실패.
  - `test_worldmap_trade_p2`, `test_worldmap_placement_a`: 위 표대로 고쳐서 통과(62 / 130 checks).
  - `test_battle3d_facing_arrows`(기본 판): 단독 재실행으로 통과(큐 54와 같은 시험). 전투 코드는 건드리지 않았다.
- 검사기: `tools/validate_*.py` 112개 중 104개 통과. 실패 8개(`validate_t08_*` 7개, `validate_korea_mvp_video_cutin_routing`)는 CI 목록 밖이고 바탕 `ad85880`에서도 똑같이 실패한다. `p1_exact_delta.py` 통과.

## 6. 남은 것
- 김작 F6 확인. 확인되면 16명 `stats_approved`를 true로 바꾸는 별도 커밋.
- 큐 56: 마등·마초(서량), 유방·한신·장량·소하(함양) 배치.
- 록비서 엑셀 빈칸(배치 성·소속 세력)은 표 1·2 값으로 채우면 된다.
