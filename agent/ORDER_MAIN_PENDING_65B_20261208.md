기준 화면: F6 → 새 게임 → (1) 장수를 파견하면 성 장수 목록에 "[파견 N턴]"이 붙고 방어전에도 안 나간다. (2) 재상 고르기가 지력 순 + 점수. (3) 동맹 제안 결과가 사신의 정치에 따라 달라진다. (4) 디버그 정보 공개를 켜도 첩보 확률이 그대로다.
합격 기준: 시험 통과, CI 6/6, p1 exact-delta 체크포인트 통과. 최종 합격은 김작 F6.

# 큐 65b — main 대기 목록 한 번에 (2026-12-08, 클코치)

근거: **김작 12-08 11:22 승인** "65b는 지금 바로. worldmap_main.gd는 승인 창을 내가 누르는 방식". 대상: 295 ㉮, 306 ㉮, 70 후속, 69~72 보고서의 main 대기 목록. (빈 성 73은 다음 큐 73b. AI 침공 4성 제한은 김작 미결정 — 건드리지 않는다.)
가지: `feature/main-pending-65b-20261208`, 시작 = 큐 62 가지 끝 `5f80bf9`(62가 main에 합쳐졌으면 main). `main` push 금지.

## 방식
- `worldmap_main.gd` 수정은 클코드 화면에 허락 창이 뜨면 **김작이 직접 누른다**. 설정 파일을 스스로 바꾸지 않는다.
- 모든 `worldmap_main.gd` 변경은 `tools/p1_exact_delta.py`에 체크포인트 `MAIN_PENDING_65B`(정확한 줄 차이)로 둔다.
- 고정 검증기 해제는 큐 36·38 방식으로 승인 단계 `QUEUE_71_ALLIANCE`를 더한다(김작 승인 근거를 주석에).

## 할 일
1. **295 세 곳:** `_is_hero_captured_for_battle`·`_get_hero_battle_exclusion_reason`에 파견 중 제외(사유 `dispatched`), `_get_hero_state_badge_text`에 파견 배지, `_populate_chancellor_assignment_dropdown`을 `sort_hero_ids(..., "chancellor")` + 점수. 파견 중 장수는 재상 후보에서 뺀다(APPROVALS 308-3).
2. **306:** `feature/diplomacy-71-full-20261208`의 커밋 `5b2eaee`를 가져와 승인 단계와 함께 넣는다.
3. **70 후속:** `_get_enemy_spy_resistance_baseline_mvp`가 디버그 공개 정보가 아니라 저장된 실제 정보만 읽게. `test_worldmap_debug_cheats.gd` 4번을 원래 기대값(공개 켜도 검증 결과 같음)으로 되돌린다.
4. **69~72 main 대기 줄:** 모병 결과 문장 실제 수, 첩보·외교 카드 상태 줄에 장수 이름, 테크트리 상세의 "남은 N턴"에 재상 속도, 재상 후보를 "수도 주둔 + 지력 순"으로 넓히기. 외교 기술 분야 = 정치(308-1).
5. 바꾼 줄 목록을 보고서 표로.

## 시험
각 항목 1개 이상(`test_main_pending_65b.gd`), 기존 65·70·71·72 시험 통과, p1·검증기 73개 통과.
## 보고
`agent/reports/REPORT_MAIN_PENDING_65B_20261208.md` + Drive 다음 빈 번호. 끝나면 73b로.
