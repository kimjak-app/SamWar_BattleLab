# 큐 57 보고서: 다테 마사무네 등록 + 다테를 센다이로 이전 (2026-12-03, 클코드)

- 지시서: `agent/ORDER_MASAMUNE_57_20261203.md`
- 가지: `feature/masamune-57-20261203` (시작 `main` `31473725f7b75393ba3b14e0bde1f957798e9480`)
- 코드 커밋: `a74d23ff97afeec154e74749676de9b1f6dfe376` (tree `9782abeab8b80bcdfe58b6717fcab5df9dbcb44c`)
- CI: C-track run 47096251918 — 첫 실행은 shard 0에서 `test_battle3d_facing_arrows` 한 개가 실패했다(1~5 shard 초록). 이 시험은 큐 56 보고서에 적은 기존 불안정 시험이다(main `25c3e55`에서도 5번 중 1번 실패, 이번 변경과 무관, 로컬 전체 347개는 통과). 재실행 권한이 없어서 이 보고서 커밋을 `[skip ci]` 없이 올려 다시 돌렸다. 두 번째 실행 결과는 아래 "CI 재실행" 줄에 적는다.
- CI 재실행: run 47101353029 (커밋 `d297870`, 코드는 `a74d23f`와 같고 이 보고서만 추가) — **6 shard 모두 초록.**
- `worldmap_main.gd`는 고치지 않았다. p1 체크포인트는 그대로다(`tools/p1_exact_delta.py` 통과).
- **김작·클코치가 정할 것 1건: 다테가 지도에서 고립된다(3절, Drive 231).**

## 1. 등록 값
| 항목 | 값 |
|---|---|
| hero_id / 이름 | `date_masamune` / 다테 마사무네 |
| 능력치 | 지휘 90, 무력 86, 지력 88, 정치 84 |
| 병종 / 역할 | cavalry / commander · assault |
| 육전·수전 보정 | 1.2 / 0.8 |
| 초기 충성 | 100 |
| 고유 특기 | 독안룡 `date_masamune_unique`: `gunner_volley` / `enemy_line`, 사거리 3, 반경 0, 위력 90, 기세 3, 지속 0, 설명 "기마철포대의 직선 관통 사격, 방어 무시" |
| stats_approved | false |
| 배정 성 | sendai |

- 큐 55와 같은 경로(`tools/convert_hero_workbook.py --roster-json`)로 넣었다. 원본은 새 파일 3개다: `roster_lords_masamune_20261203.json`, `hero_portrait_candidates_masamune_20261203.csv`, `portrait_map_masamune_20261203.csv`. 큐 55의 `roster_lords_16`은 건드리지 않았다.
- 등록 수는 179 → 180이다. 새 effect_type은 없다(`gunner_volley`는 이미 해석기가 처리한다. 시험으로 확인).
- 초상: `assets/heroes/portraits/japan/japan_date_masamune.png`, 512×512 RGB, 360,135바이트. 2K 원본은 저장소에 넣지 않았다.
  - **알림:** 원본이 세로로 길어서 가운데 자르기를 하면 투구의 초승달 장식 윗부분이 잘린다. 큐 45c에서 나온 것과 같은 현상이고, 자르기 규칙은 바꾸지 않았다. 다시 자르려면 기준을 정해 주면 된다.

## 2. 센다이·아이즈 전·후
| | 전 (main `3147372`) | 후 |
|---|---|---|
| 아이즈 | 다테, 태수 오니니와 쓰나모토, 주둔 5명, 병력 200, 금 320, 식량 340 | 주인 없는 빈 성, 주둔 0, 병력 0 (`CITY_HUD_DATA` 기본값, 아이즈만의 예외 처리 없음) |
| 센다이 | 주인 없는 빈 성, 주둔 0, 병력 0 | 다테, 태수 다테 마사무네, 주둔 6명, 병력 200, 인구 30000, 금 320, 식량 340 |
| 센다이 창고 | – | 쌀 170, 보리 170, 해산물 0, 소금 40, 목재 40, 철 20, 말 20 (씨앗 목재 2 · 철 1 · 말 1 × 20) |
| 주둔 6명 성 | 전주, 철원, 개성, 한성 | 전주, 철원, 개성, 한성, **센다이** |
| 주둔 장수 합계 | 173 | 174 |
| 주인 있는 성 / 세력 수 | 39 / 35 | 39 / 35 |

- 센다이 주둔: 다테 마사무네(태수), 오니니와 쓰나모토, 루스 마사카게, 다테 히데무네, 시로이시 무네나오, 하라다 무네타네.
- 바꾼 자료: 배치 원본 `placement_A_revised_20261128.json`(아이즈 항목 → 센다이, `garrison_cap.exceptions` 센다이 6, 결정 근거 문구), `placement_A_city_ids_20261128.csv`, `placement_A_hero_ids_20261128.csv`. 생성기를 다시 돌려 `placement_a_runtime.json`을 만들었다(검증기가 바이트 단위로 같은지 확인한다).
- 거점(home_city) 표기: 배치 원본의 그 항목 하나뿐이었고 센다이로 옮겨졌다. 장수 정의(`hero_definition_registry.gd`)에서 다테 장수 5명의 성 표기 3개 필드를 aizu → sendai로 바꿨다. 그 밖에 아이즈를 다테 거점으로 적은 자료·시험은 없다.

## 3. 3-6 확인 결과
길 자료(`rule_data_eastasia.json`)는 고치지 않았다.

| 성 | 주인(후) | 이어진 길 |
|---|---|---|
| 센다이 | 다테 | 아이즈 (육로 1개뿐, 바닷길 없음) |
| 아이즈 | 빈 성 | 에치고, 히타치, 센다이 |
| 에치고 | 우에스기 | 아이즈, 고후 |

1. **첫 출전 대상이 바뀐다.**
   - 다테: 전에는 아이즈 → 에치고(우에스기) 방향 1개가 있었다(공성 연구가 필요해서 실제 출전은 0). 후에는 **방향이 0개**다. 센다이의 유일한 길이 빈 성 아이즈로 가는데, 빈 성은 출전 대상이 아니다(큐 39 규칙).
   - 우에스기: 전에는 에치고 → 아이즈(다테)가 실제 출전 가능했다. 후에는 에치고 → 고후(다케다)만 남고 공성 연구가 필요하다. **첫 턴 실제 출전 방향 1 → 0.**
2. **인접 규칙은 그대로다.** 다만 위 표대로 센다이는 아이즈를 거쳐야만 다른 성에 닿는다.
3. **AI 공격 대상:** AI도 같은 인접 목록에서 빈 성을 빼고 고른다. 다테는 후보가 0이고, 다테를 고를 수 있는 세력도 0이다. 빈 성 점령 규칙이 생기기 전까지 다테는 전투에 들어오지 못한다(외교·교역·첩보는 그대로).
4. **세력 수는 35로 유지된다.**

- 이 내용은 Drive `231_클코드_승인요청_큐57_센다이_고립.md`로 올렸다. 이 보고서를 쓰는 시점에 `agent/APPROVALS.md`에 답이 없어서, 지시서 3-6("바뀌면 이유를 적고 기대값을 고친다")대로 진행했다. 답이 ㉯·㉰로 오면 이 가지 위에 고치는 커밋을 올린다.
- 큐 58 지시서도 아이즈를 빈 성으로 두므로 큐 58 뒤에도 같다.

## 4. 기대값을 바꾼 시험·검증기
| 파일 | 바꾼 것 | 이유 |
|---|---|---|
| `test_worldmap_placement_a.gd` | 주둔 173 → 174, 새 성 값 표의 aizu 행 → sendai, **"모든 세력이 다른 세력 성으로 가는 방향 1개 이상" → "다테만 0"** | 이전, 3절 1번 |
| `test_hero_lords_55.gd` | 등록 179 → 180, 주둔 174, 6명 성에 센다이 추가, "16명이 끝에 붙음" 검사를 "뒤에 1명 더" 기준으로 | 등록 1명, 예외 성 5곳 |
| `test_hero_register_119.gd` | 180 / 174 | 등록 1명 |
| `test_worldmap_start_stock_54.gd` | 주둔 174 | 등록 1명 |
| `test_strategic_resource_income.gd` | 표 2곳의 aizu → sendai | 다테의 성이 바뀜 |
| `hero_design_data_registry.gd` | `EXPECTED_HERO_COUNT` 180 | 등록 1명 |
| `validate_hero_design_registry.py`, `validate_hero_five_unit_assignment.py`, `validate_five_unit_type_damage_auto_battle_and_skill_parity.py`, `validate_imjin_d0_d1_worldmap_hero_integration.py`, `validate_t06_t07_playable_transaction.py` | 장수 수 180, 기병 수, 기세 3 특기 수 | 등록 1명(기병, 기세 3) |

## 5. 시험
- 새 시험 `tests/scripts/test_masamune_57.gd` (21개 검사, C-track 목록에 추가): 지시서 4절 1~5와 세력 35 · 주인 있는 성 39.
- 로컬 전체: Godot 시험 347개 실패 0. 검증기 112개 중 실패 8개는 main에서도 실패하고 CI 목록에 없는 것들이다(`validate_korea_mvp_video_cutin_routing`, `validate_t08_*` 7개). `git diff --check` 통과.

## 6. 남은 것
- 최종 합격은 김작 F6: 센다이를 누르면 주인 "다테", 태수 다테 마사무네, 초상, 주둔 6명. 아이즈는 빈 성.
- 다테 고립(3절)에 대한 결정.
- 초상 윗부분 잘림(1절)을 다시 자를지.
