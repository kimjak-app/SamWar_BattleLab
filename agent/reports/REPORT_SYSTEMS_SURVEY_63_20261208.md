# 큐 63 보고서: 재야·등용·모병·첩보·외교·재상 지금 코드 조사 (2026-12-08, 클코드)

- 지시서: `agent/ORDER_SYSTEMS_SURVEY_63_20261208.md`. 코드 수정 0줄, 문서만 커밋했다.
- 읽은 기준: 큐 61 가지 끝 `3b58e949ecdf00d1de73b9ed5d5d2823a3645c85` (`feature/portraits-516-61-20261208`). `scripts/worldmap/worldmap_main.gd`는 `main`(`39de4c2`)과 같은 파일이라 줄 번호가 `main`에서도 맞는다.
- 경로 줄임: `main` = `scripts/worldmap/worldmap_main.gd`, `wm/` = `scripts/worldmap/`
- 표기: `파일:줄 함수명`.
- 코드를 읽기만 했다. 실행으로 확인한 것은 없다. "찾지 못함"은 적어 둔 검색어로 찾지 못했다는 뜻이다.

## 한눈에
| # | 질문 | 답 |
|---|---|---|
| 1 | 재야 | 없음. 등록됐지만 성이 없는 장수 3명은 런타임 상태가 아예 없다 |
| 2 | 등용 | 없음. 성을 빼앗으면 수비 장수 일부가 자동 편입될 뿐(확률·능력치 없음) |
| 3 | 모병 | 있음. 장수 안 씀, 인구 안 줄어듦 |
| 4 | 첩보 | 있음. 장수 안 보냄, 재상의 정치 적성(0~5)으로 판정, 정보 기한 없음 |
| 5 | 외교 | 있음. 장수 안 보냄, 장수 능력치 안 씀 |
| 6 | 연구와 재상 | 일부. 재상 자리는 있지만 연구 속도에는 관여 안 함(옛 기술의 시작 조건만) |
| 7 | 장수 고르는 목록 | 5곳. 모두 주둔 배열 순서, 정렬 코드 없음 |
| 8 | 파견 중 상태 | 일부. 정식 상태는 4개뿐, 출정 때 쓰는 `"deployed"`는 정규화에서 사라짐 |
| 9 | 능력치 이름 | 4개 이름 맞음 |
| 10 | AI 사용 | 일부. 모병·외교는 다른 간이 규칙, 첩보는 표시만, 연구 없음 |
| 11 | 빈 성 출전·점령 | 없음. 주인 검사 등 5곳에서 막힘. 남한은 길로는 장사와 이어져 있다 |

---

## 1. 재야(무소속 장수) 개념 — [없음] (단, 성이 없는 등록 장수 3명은 있음)

- 재야라는 개념·상태·명령은 코드에 없다.
  - 검색어: `재야`, `ronin`, `free_agent`, `free agent`, `unaffiliated`, `wander`, `masterless`, `낭인` → `scripts/`, `tests/`에서 0건. `재야|ronin|unaffiliated` → `data/`, `docs/`에서 0건.
- 등록(248명)은 됐지만 어느 성에도 없는 장수가 3명 있다: `g255_200`(완안은술가), `g255_238`(임득경), `kim_in_mun`(김인문). 큐 60에서 자리를 내주고 빠졌다.
  - `wm/hero_definition_registry.gd:7 LEGACY_IDENTITY_DATA` — 이 3명은 `assigned_city_id`, `placement_id`가 `""`.
  - `tests/scripts/test_founders_60.gd`가 이 3명이 어느 주둔 목록·런타임 상태·보유 목록에도 없음을 검사한다.
  - `main`(`973ce84`) 때 성이 없던 6명(`ma_teng`, `ma_chao`, `liu_bang`, `han_xin`, `zhang_liang`, `xiao_he`)은 큐 58에서 서량·한에 배치됐다(`tests/scripts/test_hero_lords_55.gd:53 UNPLACED`, `:239`).
- 성이 없는 장수를 건너뛰는 곳: `wm/worldmap_registered_hero_seeder.gd:70 _seed_missing_registered_heroes`, `:110~112` — 도시 id가 비면 `continue`. 런타임 상태가 만들어지지 않는다.
- 장수 정의의 `faction_id ""`는 재야 뜻이 아니다. 대부분의 장수가 `""`이고 `placement_id`로 성에 배치된다. 세력은 성 주인에서 온다: `wm/worldmap_registered_hero_seeder.gd:124~133` (`owner_id` = 성의 `owner` → `side`/`nation`/`faction_id`). 큐 66이 `faction_id` 없음 + `ronin_city_id`로 재야를 표시하려면 이 시더와 겹치지 않게 봐야 한다.
- 전투 뒤 "주둔 해제"는 있다: `wm/battle/battle_settlement_applier.gd:257~258 _apply_hero_disposition` → `main:2187` (`unstation_hero` → `main:13347 _remove_hero_from_other_city_runtime_rosters`). 살아남지 못한 수비 장수를 성 목록에서 뺀다. 그 뒤 다시 쓰는 코드는 찾지 못함.

## 2. 등용 명령 — [없음] (전투 뒤 자동 편입만 있음)

- 플레이어가 누르는 등용·설득 명령은 없다.
  - 검색어: `등용`, `persuade`, `recruit_hero`, `hero_recruit`, `recruit_captive`, `captive` → `scripts/`(전투 폴더 제외) 0건. `recruit`는 모두 병력 모병이다(3번).
- 있는 것: 성을 빼앗으면 수비 장수 일부가 공격 세력으로 자동 편입된다. 확률도 능력치도 쓰지 않는다.
  - `wm/battle/battle_result_service.gd:169~215 _build_defender_disposition_plan`
    - 생존 수비 장수를 id 순으로 정렬한다(`:190`).
    - 도망갈 인접 자국 성이 없거나 그 세력의 남은 성이 0이면 전원 편입(`:187~188` `align_all`).
    - 아니면 `max(1, floor(생존 수 / 3))`명 편입, 나머지는 인접 자국 성으로 도망(`:189`, `:194~202`).
  - 적용: `wm/battle/battle_settlement_applier.gd:245~263 _apply_hero_disposition` → `main:7302 _apply_battle_settlement_hero_faction` (`acquired_from_faction_id`, `acquired_transaction_id` 기록, `main:7315~7316`).
- 포로 상태(`captured`)는 있지만 포로를 등용하는 코드는 없다. `wm/battle/battle_result_service.gd:149 `(패한 쪽 성 장수 최대 2명에게 첫째 `wounded`, 둘째 `captured`를 붙이는 대체 경로) 뒤에 포로를 풀거나 쓰는 코드는 찾지 못함.

## 3. 모병 — [있음] 장수 안 씀, 인구 안 줄어듦

- 모병(즉시, 버튼): `wm/military/military_controller.gd:217 can_recruit_troops`, `:237 recruit_troops`
  - 조건: 내 성, 100 단위, 평시, 충성도 40 이상.
  - 한도: 충성도 40/60/80/90 이상 → 100/200/300/500명 (`:199 get_recruitment_limit_by_loyalty`).
  - 비용: 금 = 인원, 식량 = 인원/2 (`:212 calculate_recruitment_cost`). 지불은 `main:8002 _apply_recruitment_cost`.
  - UI는 100명 고정으로 부른다: `scripts/worldmap_city_info_panel_base.gd:1647` (`recruitment_requested.emit(_current_city_id, 100)`) → `main:2503 _on_city_info_recruitment_requested`.
- 징병(턴마다 자동): `wm/military/military_controller.gd:153 apply_city_conscription_for_world_turn`
  - 상한 = 인구 × 충성도 구간 비율(0~0.50) (`:121 get_conscription_capacity_by_loyalty`). 여유 = 상한 − 현재 병력(`:145`).
  - 턴당 +100까지, `conscription_system` 완료 시 ×1.10 (`:149`, `:178~179`). 성 기술 `barracks`가 없으면 0 (`:180~182`).
- 장수: 두 경로 모두 장수를 읽지 않는다.
- 인구: 읽기만 한다(`:126`, `:173`). 병력이 늘어도 `population`을 줄이는 코드는 없다. `main`에서 `population`을 쓰는 곳은 읽기·합계뿐이다(`main:1839`, `main:7274`, `main:10336`, `main:12200`).
- `recruitable_troops` 검색 → 0건.

## 4. 첩보·정찰 — [있음] 장수 안 보냄, 재상 적성으로 판정, 정보 기한 없음

- 행동 5개: 정탐 / 민심 교란 / 성 충성도 교란 / 반란 조장 / 이간질. `wm/actions/spy_action_service.gd:136 _get_spy_action_definition`
- 장수를 보내지 않는다. 대상 성만 고른다(`:65 execute`, `:156 _validate_spy_action`). 판정에 쓰는 것은 세력 재상의 정치형 적성(0~5)이다.
  - 조건: 재상 있음, 정치 적성 1 이상, 쿨다운 0 (`:314 _can_gather_spy_info`).
  - 성공률: 적성 5/4/3/2/1 → 80/65/50/35/20% (`:235 _get_spy_info_success_chance`). 기술 보정 `:1472`.
  - 발각률: 20 + 치안·충성 가산, 재상이 정치형이면 −10 (`:270 _calculate_spy_detection_chance`). 발각 시 관계 −6 (`:20`).
  - 보이는 항목: 적성 1 = 병력 추정, 2 = 병력, 3 = +자원·장수, 4 = +민심·충성, 5 = +태수·기술 (`:290`, `:297`).
  - 적성 값은 `main:12009 _get_current_chancellor_political_aptitude` (`chancellor_primary_type == "political"`일 때 `chancellor_primary_aptitude`).
- p3(정확 보고): `wm/actions/spy_intel_snapshot_service.gd:9 build_snapshot` — 성의 실제 `resource_stock` 9종과 장수 명단(`normal`·`wounded`만, `:62`), `observed_turn`을 담는다. 호출은 `spy_action_service.gd:451 _build_exact_spy_intel_snapshot`.
- 정보 유지 기간: 기한이 없다. `_player_state["city_intel"][성]`에 저장되고 다음 성공 보고가 덮어쓸 때까지 그대로다.
  - 저장: `wm/actions/spy_controller.gd:119 _record_city_intel_from_spy_result` (실패 시 저장 안 함 `:120`).
  - 정리: `wm/actions/spy_controller.gd:88 normalize_city_intel_registry` — 만료·경과 턴 처리 없음.
  - 표시: `wm/ui/worldmap_hud_connect_presenter.gd:44~45 format_intel_card` — "정탐 결과 · N턴"으로 관측 턴만 적는다.
  - 테스트 주석: `tests/scripts/test_worldmap_spy_intel_p3.gd:17~18` (항목 12).
- 쿨다운: 정탐 1턴(`:17`, `:473`), 그 밖 2턴, 이간질 12턴(`:19~30`).
- 빈 성은 첩보 대상이 아니다: `spy_action_service.gd:179~181`.

## 5. 외교 — [있음] 장수 안 보냄, 장수 능력치 안 씀

- 행동 5개: `envoy`, `tribute`, `trade_agreement`, `restore_relations`, `alliance_proposal`. `wm/actions/diplomacy_action_service.gd:11~15`, 실행 `:26 execute`.
- 장수·재상·능력치를 읽지 않는다. `diplomacy_action_service.gd`, `diplomacy_controller.gd`, `strategy_request_service.gd`, `diplomacy_presentation_helper.gd`에서 `hero`, `chancellor`, `aptitude`, `leadership`, `politics`, `intelligence` 검색 → 0건.
- 판정에 쓰는 것: 관계 점수, 비용, 쿨다운, 기술 보정.
  - 동맹 수락값 = 관계 점수 + 금/20 + 비단/10 − 기간 벌점, 그 뒤 기술·상대 보정 (`diplomacy_action_service.gd:246 calculate_alliance_acceptance_chance`, `wm/actions/diplomacy_controller.gd:517 _get_modified_diplomacy_success_chance_mvp`). 기준 70 (`:20`).
- 접수 → 턴 끝 정산 구조다: `wm/actions/strategy_request_service.gd:49 submit_player_diplomacy` (비용은 접수 때 예약, 결과는 다음 턴. `:28~33`).
- 빈 성 주인은 외교 상대가 아니다: `strategy_request_service.gd:342~343`.

## 6. 연구 속도와 장수·재상, 세력 단위 자리 — [일부]

- 세력 단위 자리는 재상 하나가 있다.
  - 플레이어: `_player_state["chancellor_id"]`. 후보는 수도(없으면 `hanseong`, 그다음 첫 보유 성)에 주둔한 장수 중 재상 적성이 1 이상인 장수다. `main:13628 _get_player_chancellor_candidate_city_id`, `main:13643 _is_valid_player_chancellor_candidate`, `main:13658 _get_player_chancellor_candidate_hero_ids`.
  - AI: `_player_state["faction_chancellors"]`. `main:13695 _ensure_faction_chancellors_seeded`, `main:13756 _find_best_chancellor_candidate_for_faction`, 점수 `main:13784 _score_faction_chancellor_candidate` (적성 주 ×10 + 부 ×5, 적성이 없으면 정치·지력·지휘 중 최댓값).
  - 재상 정책: `main:13823 _populate_chancellor_policy_dropdown`, 수입 반영 `main:11578 _apply_chancellor_policy_to_income_totals`.
  - `minister`, `chancellor` 외 다른 세력 단위 자리 → 찾지 못함 (검색어: `minister`, `재상`, `chancellor`, `advisor`는 검색 안 함).
- 연구 속도에는 장수·재상이 관여하지 않는다.
  - 내정 기술 트리: 기간은 정의값 또는 단계별 고정 2/3/5/7/8턴. `wm/domestic_tech/domestic_tech_research_rules.gd:39 get_research_duration_turns`, `wm/domestic_tech/domestic_tech_helpers.gd:19 get_tier_duration_turns_mvp`. 턴마다 1씩 준다 `wm/domestic_tech/domestic_tech_research_service.gd:394~395`. 시작 `main:9775 _start_domestic_tech_research_mvp`.
  - 이 서비스 파일에서 `chancellor`, `hero`, `governor`, `speed` 검색 → 기간 관련 0건.
  - 정의의 `governor_aptitudes`는 표시에만 쓴다: `wm/domestic_tech/domestic_tech_tree_presentation_controller.gd:1636 _format_domestic_tech_governor_aptitudes_mvp`.
- 옛 국가·성 기술에는 "시작 조건"으로만 관여한다(속도 아님).
  - 국가 기술: 재상 주 적성 유형이 맞아야 시작 `main:9964~9967 _check_national_tech_requirements` (`main:9941 _get_current_chancellor_aptitude_type`).
  - 성 기술: 태수 적성 유형이 맞아야 시작 `main:10306~10309`, `main:10268 _get_city_governor_aptitude_type`.
  - 기간은 단계 고정 4/9/18/28/30턴 `main:9919 _get_tech_duration_turns`, 턴마다 −1 `main:10502 _advance_national_tech_progress_for_world_turn`.

## 7. 장수 선택 목록 UI와 정렬 — [있음] 정렬 코드는 없음

모든 목록이 성의 `stationed_hero_ids` 배열 순서 그대로다. 능력치·이름 정렬은 없다. (`sort_custom`, `.sort()` 검색: `player_attack_deployment_service.gd`, `player_attack_deployment_panel.gd`, `worldmap_city_info_panel*.gd` → 0건)

| 명령 | 목록 만드는 곳 | 순서 |
|---|---|---|
| 출정 준비 | `wm/military/player_attack_deployment_service.gd:50 get_deployable_heroes` → `scripts/player_attack_deployment_panel.gd:152 _populate` | 출발 성 주둔 순서. 부상·포로·사망은 빠진다(`:56`). 첫 줄만 기본 선택(`index == 0`). |
| 방어 준비 | `main:6819 _build_defense_deployment_payload` (같은 패널, 같은 함수) | 방어 성 주둔 순서 |
| 태수 임명 | `scripts/worldmap_city_info_panel_base.gd:345 _setup_governor_assign_option` | "미임명" 다음 주둔 순서. 상태 거르기 없음. 검증은 주둔 여부만 `wm/economy_city/city_administration_service.gd:36 validate_governor_assignment`. |
| 무장 이동 | `scripts/worldmap_city_info_panel_base.gd:1483 _refresh_hero_transfer_panel`, `:1503 _populate_transfer_option` | 장수 = 주둔 순서, 대상 성 = 인접 내 성을 길 데이터 순서로(`:1521 _get_adjacent_player_city_ids`). 이동 처리 `main:2538 _transfer_stationed_hero_between_player_cities`. |
| 재상 임명 | `main:13803 _populate_chancellor_assignment_dropdown` | "미임명" 다음 후보 성 주둔 순서. 현재 재상이 후보 성에 없으면 맨 앞에 "(현재 임명)"으로 넣는다. |

- 주둔 순서의 출처: 배치 파일 순서 → 이동·편입 때는 뒤에 붙는다(`main:2554~2555`, `wm/worldmap_registered_hero_seeder.gd:117~119`).
- 줄에 보이는 능력치: 출정 패널은 `war`, `intelligence`, `leadership` (`scripts/player_attack_deployment_panel.gd:212 _add_hero_row`).
- 첩보·외교·모병·연구에는 장수 선택 목록이 없다.

## 8. 장수 "행동 중(파견 중)" 상태 — [일부]

- 정식 상태는 4개뿐이다: `normal`, `wounded`, `captured`, `dead`. `main:170~173`, 정규화 `main:13263 _normalize_hero_runtime_state` (다른 값은 `normal`로 바뀐다).
- 출전 잠금: 부상·포로·사망이면 출전 불가. `main:7637 _is_hero_captured_for_battle`, 사유 `main:7651 _get_hero_battle_exclusion_reason` (`dead` / `captured` / `wounded_recovery`). 쓰는 곳 `main:6458 _get_available_player_attack_main_hero_ids`, `player_attack_deployment_service.gd:56`.
- 부상 회복: 기본 3턴 `main:174 DEFAULT_WOUNDED_RECOVERY_TURNS`, `wm/military/wounded_recovery_service.gd:136 advance_recovery_month`.
- 출정 중 표시: 출발할 때 장수를 성 목록에서 빼고 도시를 `""`, `status`를 `"deployed"`로 쓴다. `wm/military/player_attack_deployment_service.gd:232~252 move_generals_for_expedition` (`:246`).
  - 그러나 `"deployed"`는 정규화가 아는 값이 아니다(위 `main:13263`). 이 값을 읽어 잠그는 코드는 찾지 못함. 잠금은 "성 주둔 목록에 없어서 목록에 안 뜬다"로만 생긴다.
- `busy`, `mission`, `dispatched`, `파견` 상태 → 찾지 못함 (`main`에서 `deployed|in_battle|on_expedition` 검색: 병력 선차감 인자 이름 1건뿐, `main:10860`).
- 태수·재상 겸임 잠금, 재상의 출전 잠금 → 찾지 못함.

## 9. 능력치 필드 이름 — [있음] 4개 이름이 맞다

- 원본: `data/heroes/generated/hero_base_stats.json` — `stats: {leadership, martial, intelligence, politics}`.
- 읽는 곳: `wm/hero_design_data_registry.gd:75 get_base_stats` → `wm/hero_runtime_factory.gd:63 build_runtime_hero` (`:89~96`).
  - `leadership`와 같은 값으로 `command`, `martial`과 같은 값으로 `war`를 함께 쓴다(옛 이름). `:91~94`.
  - 이 6개 키는 전투 페이로드에서 덮어쓸 수 없다: `:40 BATTLE_AUTHORITY_KEYS`.
- 등록부: `wm/hero_definition_registry.gd:258 HERO_DATA` (공장이 한 번 조립). 월드맵은 `main:13236 _get_hero_entry` (정의 + 런타임 상태 합침)로 읽는다.
- `design_stats` 검색 → 0건 (그 이름의 필드는 없다).
- 월드맵 명령에서 읽는 곳
  - 출정 목록 표시: `player_attack_deployment_service.gd:67~69` (`war`, `intelligence`, `leadership`).
  - 전투 데이터: `wm/battle/battle_context_service.gd:409 _get_hero_battle_data_for_battle_context`.
  - 자동 전투: `wm/t03/auto_battle_resolver.gd:153~154 _hero_modifier` (`leadership`, `war`).
  - AI 재상 고르기(적성 없을 때만): `main:13790 _score_faction_chancellor_candidate` (`politics`, `intelligence`, `command`, `leadership`).
  - 능력치 줄 표시: `main:13897 _format_hero_stats`, `scripts/worldmap_city_info_panel_base.gd:1404 _format_hero_stats`, `hero_runtime_factory.gd:209 format_stat_line`.
- 지휘 한도는 `leadership`이 아니라 계급(`command_rank`)에서 온다: `battle_context_service.gd:484 _get_hero_command_limit_for_city_mvp`.
- 첩보·내정 효과·연구 조건은 4개 능력치가 아니라 `chancellor_primary_type` / `chancellor_primary_aptitude` (0~5)를 쓴다. 이 필드가 있는 장수는 248명 중 39명이다(`hero_definition_registry.gd`에서 `chancellor_primary_type` 39건).

## 10. AI 세력이 위 명령을 쓰나 — [일부]

AI 턴 진입: `wm/turn/worldmap_turn_controller.gd:92 run_enemy_turn` → `main:1356~1360` → `main:5489 _process_enemy_faction_turn_mvp`, `main:5446 _roll_enemy_invasion_event_mvp`.

| 명령 | AI 사용 | 근거 |
|---|---|---|
| 등용 | 없음 | 명령 자체가 없다. 전투 뒤 자동 편입(2번)은 AI 공격에도 같이 적용된다. |
| 모병 | 일부(다른 규칙) | 세력마다 턴당 성 1곳에 병력 +60, 전선이면 +40, 재상이 있으면 +20, 최대 120. 비용·충성도·인구 조건 없음. `main:5830 _apply_enemy_city_reinforcement_mvp`, 상수 `main:105~108`. 성 고르기 `wm/military/enemy_warfare_service.gd:261 pick_enemy_city_for_turn_action`. |
| 첩보 | 표시만 | 결과가 `"effect": "display_only"`다. `main:6053 _build_enemy_spy_pressure_follow_up_result_mvp` (`main:6074`). 플레이어 성 수치는 안 바뀐다. |
| 외교 | 일부 | 턴당 AI 세력 한 쌍의 관계 점수를 조금 올리거나 내린다. `main:5954 _apply_enemy_diplomacy_follow_up_mvp`. 접수 장부의 AI 경로(`strategy_request_service.gd:107 submit_strategy_request`)는 있지만 부르는 곳을 `scripts/`에서 찾지 못함(주석 "P5"). |
| 연구 | 없음 | `main:11491` `"enemy_research_advanced": false`. AI 수치는 고정 기준값 함수로 낸다(`main:4010 _get_enemy_city_economy_baseline_mvp` 등). |

- AI 침공 후보는 4개 성(`hanseong`, `pyeongyang`, `gyeongju`, `sabi`) 사이로만 한정된다: `main:103 T03_KOREA_CITY_IDS`, `enemy_warfare_service.gd:284 get_invasion_pairs`, `:300 is_invasion_pair_eligible`. 침공 확률 20% `main:100`.
- AI 생산도 같은 4개 성만 돈다: `main:11466 _apply_ai_city_production_for_world_turn_mvp` (`main:11474`).

## 11. 빈 성 출전·점령 — [없음] 여러 곳에서 막힌다

규칙 파일: `wm/worldmap_unclaimed_city_rules.gd:17 is_unclaimed_owner` (주인 `""` = 빈 성). 머리 주석(`:4~9`)에 "점령이 설계되기 전까지 출전 대상에서 뺀다"고 적혀 있다.

막히는 곳(플레이어 출전)
1. `main:6413~6414 _get_player_attack_block_reason` — `_is_city_owned_by_enemy_mvp`가 거짓이라 "적 도시만 공격할 수 있습니다."를 돌려준다. `main:6318 _is_city_owned_by_enemy_mvp`는 주인이 비어 있으면 거짓이다.
2. 같은 검사가 출정 확정 때 다시 돈다: `wm/military/player_attack_deployment_service.gd:85~88 validate` (`attack_blocked`).
3. 1을 풀어도 전투 문맥에 수비 장수가 0명, 병력이 0이다. `wm/battle/battle_context_service.gd:127 _build_player_attack_battle_context` (수비 명단 = 성 주둔 장수). 빈 성은 `troops 0`, `hero_ids []` (`main:613` 주석, `main:641`·`:643`).
4. 이겨도 주인이 안 바뀐다: `wm/battle/battle_result_service.gd:43` (`transfer_required`는 `old_owner`가 비어 있지 않아야 참).
5. 적용 단계도 막는다: `wm/battle/battle_settlement_applier.gd:190~192 _apply_faction_transfer` (`old_owner`가 비면 `incomplete_faction_transfer` 경고 후 반환).

막히는 곳(AI)
- `wm/military/enemy_warfare_service.gd:300 is_invasion_pair_eligible` — 4개 성 밖이면 거짓(`:301~302`), 수비 주인이 비면 거짓(`:305`), 수비 장수가 없으면 거짓(`:309~310`).
- `wm/t03/strategic_battle_transaction_service.gd:103`, `:110~111 prepare` — 위 자격 검사와 "수비 장수 없음" 거부.

길 데이터
- `worldmap3d/maps/eastasia/rule_data_eastasia.json` `roads`에 `["lingnan","changsha"]`, `["aizu","sendai"]`, `["aizu","echigo"]`, `["aizu","hitachi"]`가 있다. `lingnan`과 `sendai`는 `roads`에 각 1건뿐이고 `sea_routes`(1216줄 이후)에는 없다.
- 이웃은 이 파일에서 읽는다: `wm/worldmap_city_roster_service.gd:70 _links_by_city`, `main:6351 _get_city_neighbors_mvp`.
- `lingnan`, `changsha`, `sendai`, `aizu`의 `CITY_HUD_DATA` 기본 주인은 `""`이다(`main:641`, `:643`, `:638`, `:627`). 주인은 배치 파일이 채운다: `sendai`·`aizu` = `date`, `lingnan` = `southern_han`(큐 58, `data/worldmap/placement_a_runtime.json`). `changsha`는 빈 성으로 남아 있다.

"빈 성 점령 규칙이 생기면 풀리는 구조인가" — 코드로 본 판단
- 길과 출발 성 찾기는 주인과 무관하다. `main:6433 _find_player_attack_source_city`는 대상의 이웃 중 내 성을 찾을 뿐이다. 그래서 `lingnan → changsha`, `sendai → aizu`는 길 쪽에서는 이미 이어져 있다.
- 따라서 막는 것은 길이 아니라 주인 검사다. 위 1·2(같은 함수)가 풀리면 출정 창까지는 열린다.
- 다만 한 곳만 풀어서는 점령이 끝나지 않는다. 3(수비 0명·병력 0인 전투), 4·5(주인 이전이 `old_owner` 비어 있음을 거부)가 따로 남는다. 전투 없이 점령하는 경로는 코드에 없다.
- AI 쪽은 빈 성 규칙과 별개로 4개 성 한정(`main:103`) 때문에 그 밖의 성을 공격하지 않는다. 빈 성 규칙만으로는 AI가 빈 성을 차지하지 않는다.
- 남한(Drive 274): 유일한 길이 빈 성 `changsha`라서 지금은 출전 대상이 0곳이다. 1·2가 풀리면 `lingnan → changsha` 출정 창은 열리지만 3~5가 남는다. 즉 "빈 성 점령 규칙"이 1~5를 모두 다루면 풀리고, 주인 검사만 풀면 안 풀린다.
- 과거 사례(`sendai` → 빈 성 `aizu`)는 규칙이 아니라 데이터로 풀었다. `aizu`를 `date` 성으로 배치했다(`tests/scripts/test_aizu_57b.gd:1~14`, `:160~165` "다테의 출전 대상: 아이즈 → 에치고, 센다이는 없음").

---

## 큐 65~72가 다시 쓸 수 있는 것

| 큐 | 이미 있는 것 | 없는 것 |
|---|---|---|
| 65 장수 고르기 창 | 출정 패널의 장수 줄(`player_attack_deployment_panel.gd:212`), 주둔 장수 뽑기(`player_attack_deployment_service.gd:50`) | 정렬, 여러 명령이 같이 쓰는 창 |
| 66 재야 | 등록 파이프라인, 시더 | 재야 상태, 성이 없는 장수의 런타임 상태 |
| 68 등용 | 세력 바꾸기 `main:7302`, 성 목록에 넣기(무장 이동 `main:2538`) | 명령, 확률식 |
| 69 모병 | `military_controller.gd:217`·`:237`, 비용 `main:8002` | 장수 관여, 인구 감소 |
| 70 첩보 | 행동 5개·판정·저장·p3 보고 | 장수 파견, 정보 기한 |
| 71 외교 | 행동 5개, 접수→턴 끝 정산 | 장수 파견 |
| 72 재상 | 재상 자리·후보·AI 고르기 | 연구 속도 연결 |

- 공통으로 없는 것: 장수 "파견 중" 상태와 잠금(8번). 68~71이 장수를 보내려면 이것부터 필요하다.

## 설계할 때 알아야 할 것

- 지금 "장수를 어딘가로 보내는" 명령은 출정·방어·무장 이동뿐이다. 첩보·외교·모병·연구는 장수를 고르지 않고, 첩보·옛 기술 조건만 재상(또는 태수)의 적성 유형·등급을 읽는다.
- 재상 적성 필드(`chancellor_primary_type` 등)는 248명 중 39명에게만 있다. 4대 능력치(`leadership`/`martial`/`intelligence`/`politics`)는 전원에게 있지만 월드맵 명령 판정에는 거의 쓰이지 않는다(자동 전투, AI 재상 고르기 정도).
- 장수 상태는 `normal`/`wounded`/`captured`/`dead` 4개만 저장·정규화된다. 출정 때 쓰는 `"deployed"`는 정규화에서 `normal`로 바뀌므로, "파견 중" 잠금을 만들려면 정규화(`main:13263`)와 출전 제외(`main:7637`)를 함께 봐야 한다.
- 모든 장수 목록은 `stationed_hero_ids` 배열 순서다. 정렬 함수가 하나도 없다.
- 등록됐지만 성이 없는 장수 3명은 런타임 상태가 아예 없다(`_hero_runtime_states`에 키 없음). 시더는 도시가 빈 장수를 건너뛴다.
- 빈 성은 길로는 이어져 있고 주인 검사에서 막힌다. 막는 곳은 출전 사유(1곳, 2번 호출), 전투 문맥(수비 0), 주인 이전(2곳), AI 자격(1곳)으로 나뉘어 있다. AI 침공·생산은 그와 별개로 4개 성에 한정돼 있다.
