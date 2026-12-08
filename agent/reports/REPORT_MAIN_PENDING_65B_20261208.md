# 큐 65b 보고 — main 대기 목록 한 번에 + 306 동맹 + 다른 세력 성 창 (2026-12-08, 클코드)

- 가지: `feature/main-pending-65b-20261208` (시작 `5f80bf9` = 지금 `main`)
- 코드 커밋: `1c2309c3578ba830532a7c8de3b4c202f0d58eec` (tree `25cff986fed2fa30fc8cce20e1d9443da6b5ee2c`)
- 검증기 커밋: `18bbcb9a777934663d596fc4f1fb5bc03913673f` (tree `0299f08a928557e2bf77143548505cbd16ba8e60`)
- 근거: 김작 12-08 11:22·11:52 승인(APPROVALS). `worldmap_main.gd` 편집은 편집 도구로 했고 설정 파일은 바꾸지 않았다. 편집 때 승인 창은 뜨지 않고 그대로 통과했다(막는 설정 줄이 원래 없었다).
- 모든 숫자는 기존 `officer_actions_tuning.json`의 임시값 그대로다. 새 숫자는 없다.

## 1. 된 것 (기준 화면 순서)
1. **파견 중 장수**: 방어전·자동 전투·출전 목록에서 빠지고(사유 `dispatched`), 성 장수 목록에 "[파견 N턴]"이 붙는다. 턴이 지나면 돌아온다. 전투 부상이 같이 있으면 부상이 먼저 표시된다.
2. **재상 고르기(왼쪽 패널)**: 수도에 주둔한 장수 전원이 후보다(재상 적성 조건을 뺐다). 지력 높은 순, 줄마다 "재상 97" 점수. 파견 중 장수는 후보에서 빠진다. 재상에게는 "[재상]" 표시가 붙는다.
3. **동맹 제안(306 ㉮)**: 옆 가지 커밋 `5b2eaee`를 가져왔다. 수락 점수가 사신의 정치로 움직인다(`clamp(p + (정치 − 60)/100 × 0.30, 0.05, 0.95)`, 임시값).
4. **디버그 정보 공개**: 적 성의 첩보 저항 기준이 저장된 실제 정보만 읽는다. 공개를 켜도 정탐 확률이 그대로다. `test_worldmap_debug_cheats.gd` 4번을 원래 기대값으로 되돌렸다.
5. **69~72 main 대기 줄**: 성 창 모병 결과 문장이 실제 늘어난 수를 적는다. 첩보 카드 상태 줄에 "정탐 장수 정도전(지력 97)", 외교 카드 상태 줄에 "사신 정도전(정치 99)"이 붙는다(보낼 장수가 없으면 "없음"). 진행 중 연구 문장이 "(남은 6턴 → 재상 속도로 5턴)"이 된다.
6. **추가(김작 F6 11:44) 다른 세력 성 창**: 아래 3절.

## 2. `worldmap_main.gd` 바뀐 줄 (26줄, p1 체크포인트 `MAIN_PENDING_65B`)
| 함수 | 바뀐 것 |
|---|---|
| `_on_city_info_recruitment_requested` | 결과 문장의 "+N"을 요청량 대신 실제 증가량으로 (1줄) |
| `_refresh_diplomacy_action_card` | 상태 줄 뒤에 사신 이름 (1줄) |
| `_get_enemy_spy_resistance_baseline_mvp` | 저장된 정보만 읽기 (1줄) |
| `_refresh_spy_action_card` | 상태 줄에 정탐 장수 (1줄 추가) |
| `_get_hero_state_badge_text` | 끝에서 파견·재상 배지 (1줄) |
| `_is_hero_captured_for_battle` | 끝에서 파견 중이면 제외 (1줄) |
| `_get_hero_battle_exclusion_reason` | 끝에서 사유 `dispatched` (1줄) |
| `_format_domestic_tech_active_research_summary_mvp` | 재상 속도 예상 턴 덧붙임 (2줄 바뀜, 1줄 추가) |
| `_is_valid_player_chancellor_candidate` | 재상 적성 조건 3줄 → `return true` 1줄 |
| `_get_player_chancellor_candidate_hero_ids` | 파견 중 제외, 지력 순 정렬 (2줄) |
| `_populate_chancellor_assignment_dropdown` | 줄 끝에 점수 (1줄) |

## 3. 다른 세력 성 창이 첩보 결과를 안 읽던 원인과 고친 것
원인(재현으로 확인):
- 성 창 오른쪽은 HUD가 넘겨준 **저장된 정보의 복사본**만 읽었다. 외교·첩보 탭은 첩보 프레젠터를 읽는다. 그래서 디버그 정보 공개(저장하지 않음)는 탭에만 보이고 오른쪽 칸에는 안 보였다. 김작 스크린샷의 "태수 확인 / 충성도 50"은 이 경우로 보인다(실제 정탐 보고에는 그 두 항목이 없었다) [추정].
- 주둔 무장 칸은 다른 세력 성이면 **항상 잠금 문구만** 그렸다. 장수 정보가 있어도 그리는 코드가 없었다.
- 큐 70의 정탐 보고는 병력·재고·장수뿐이라 **태수·충성도 항목이 없었다**.

고친 것(`scripts/worldmap_city_info_panel_base.gd`, `spy_action_service.gd`):
- 성 창이 탭과 **같은 한 곳**(첩보 프레젠터의 정보)을 읽는다. 태수·충성도·주둔 무장 세 칸이 같이 쓴다. 디버그 공개도 이 길로 보이고 저장은 안 된다.
- 주둔 무장 칸: "확인된 장수 N명" + 장수마다 초상·이름·관측된 능력치 4개(태수는 "태수 ·" 표시). "재야 장수 N명" 줄은 따로 있는 단추 그대로다.
- 정탐이 장수까지 본 온전한 보고면 **충성도·태수도 같이** 담는다. 적의 방해로 깎인 보고(추정 병력 등)는 그대로다.
- 30턴 지난 보고: 세 칸이 다시 잠기고 "오래된 정보 · 추가 정탐 필요"로 표시된다.
- 다른 세력 성에서는 태수 고르기 드롭다운과 정책("균형 운영")을 숨긴다. 내 성에서는 다시 보인다.

## 4. 고정 검증기 (큐 36·38 방식 승인 단계)
- `tools/p1_exact_delta.py`: 체크포인트 `MAIN_PENDING_65B`(main 26줄 정확한 차이), 승인 단계 `QUEUE_71_ALLIANCE`(`diplomacy_action_service.gd` 13줄, `test_worldmap_diplomacy_alliance_extraction.gd` 2줄, 컨트롤러 `_build_diplomacy_action_validation_context` 2줄). 주석에 김작 승인 시각.
- M-7·M-8·M-9 검증기 3개(`wounded_recovery`, `t03_battle_presentation`, `player_attack_deployment`): 보호 함수 `_is_hero_captured_for_battle`, `_get_hero_battle_exclusion_reason`이 승인된 2줄 차이일 때만 통과.
- `validate_worldmap_diplomacy_controller_extraction.py`: 옮긴 컨트롤러 함수 비교가 승인 단계를 거치게 1줄.
- 처음에 걸린 검증기는 11개였고 지금 73개 모두 통과한다. main과 고정 파일에 한 줄을 더 넣으면 다시 실패하는 것도 확인했다.
- 이번에 손댄 고정 파일은 외교 2개(`diplomacy_action_service.gd`, `diplomacy_controller.gd`)뿐이다. 전투 쪽 4개는 73b·75에서 쓴다.

## 5. 기존 시험 기대값이 바뀐 곳
- `test_chancellor_72.gd` 10번: 한성 재상 후보 3명 → 6명(정도전·이순신·곽재우·권율·고경명·김덕령).
- `test_worldmap_debug_cheats.gd` 4번: 원래 기대값으로 되돌림.
- `test_diplomacy_71.gd`, `test_worldmap_diplomacy_alliance_extraction.gd`: `5b2eaee`의 것.

## 6. 알아둘 것
- AI 장수(큐 74)도 파견 기록을 쓰므로 같은 제외 규칙을 받는다. 파견이 1턴이라 플레이어 턴에는 모두 돌아와 있다(시험 2번: 기록은 있고, 방어에서 빠진 AI 장수 0명). AI끼리의 전투는 AI 장수 명령보다 먼저 처리되어 영향이 없다.
- 재상은 전투 제외 함수에 넣지 않았다(지시서는 파견 중만). 재상의 출전·명령 제외는 큐 72의 main 밖 처리 그대로다. 방어전에서 재상을 뺄지는 정해 주면 넣는다.
- 테크트리 상세의 "남은 기간: N턴 / 총 M턴" 줄은 main이 아니라 `domestic_tech_tree_presentation_controller.gd`가 그린다. 이 줄은 그대로 두었고, 같은 창의 "연구 진행 중: …(남은 N턴 → 재상 속도로 M턴)" 줄에 반영했다.
- 큐 70의 "정탐 결과를 1턴 뒤에 주기"는 지시서 할 일에 없어 하지 않았다.
- 다른 세력 성 창은 헤드리스 시험으로만 확인했다. 실제 F6 화면은 보지 않았다.

## 7. 시험과 검증
- 새 시험 `tests/scripts/test_main_pending_65b.gd` 53개 통과(CI 목록에 추가): 파견 중 제외·배지·복귀, AI 장수 복귀, 재상 후보·드롭다운, 동맹 수락률, 디버그 공개, 모병 문장, 첩보·외교 카드, 연구 문장, 다른 세력 성 창 세 상태(정탐 전 / 성공 직후 / 30턴 뒤) + 디버그 공개.
- 전체 로컬 점검(전투 시험을 뺀 CI 시험 + WorldMap3D 시험 99개, 4개 동시): 98개 통과. `test_worldmap_placement_a` 1개는 동시에 돌 때 저장 파일이 겹쳐 실패했고(알려진 현상), 혼자 다시 돌려 130개 통과했다.
- CI 검증기 73개 모두 통과.
- 실제 F6 화면은 보지 않았다.

## 8. 고친 파일
- `scripts/worldmap/worldmap_main.gd`(26줄), `scripts/worldmap_city_info_panel_base.gd`, `scripts/worldmap/actions/spy_action_service.gd`, `spy_presentation_helper.gd`, `diplomacy_action_service.gd`, `diplomacy_controller.gd`, `scripts/worldmap/officer/chancellor.gd`, `envoy_mission.gd`, `spy_mission.gd`
- 검증기: `tools/p1_exact_delta.py`, `validate_worldmap_diplomacy_controller_extraction.py`, `validate_worldmap_wounded_recovery_service_extraction.py`, `validate_worldmap_t03_battle_presentation_extraction.py`, `validate_worldmap_player_attack_deployment_service_extraction.py`
- 새 파일: `tests/scripts/test_main_pending_65b.gd`(+ `.uid`), 이 보고서
