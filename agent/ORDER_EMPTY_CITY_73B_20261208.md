기준 화면: F6 → 내 성 옆 빈 성으로 출전 → 의병장 1명과 의병 100명과 전투 → 이기면 내 성. 
합격 기준: 시험 통과, CI 6/6, p1 체크포인트·승인 단계 통과. 최종 합격은 김작 F6.

# 큐 73b — 빈 성 출전·점령 마무리 (2026-12-08, 클코치)

근거: 김작 12-08 11:22 승인(65b와 같은 묶음), 309 답(APPROVALS 07:50: 의병장 ㉮).
가지: `feature/empty-city-73b-20261208`, 시작 = 65b 끝. 73 가지의 커밋 `2130f2a`(의병 규칙·시험)를 가져온다. `main` push 금지.

## 할 일 (309 4절 순서 그대로)
1. `_get_player_attack_block_reason`: "적 도시 또는 빈 성". p1 체크포인트 `EMPTY_CITY_73B`.
2. **의병 병력 100**(김작 12-08 11:16, Drive 314 — tuning `empty_city.militia_troops` 80 → 100). 의병장 1명: 이름 "의병장", 능력치 낮음(tuning 파일), 등용·포로·재야 대상 아님, 등록 장수 수에 세지 않음.
3. `battle_result_service.gd`·`battle_settlement_applier.gd`: 옛 주인 없음이어도 주인 이전. 승인 단계 `QUEUE_73B_EMPTY_CITY`.
4. 패배 시 의병 저장·턴 끝 회복 연결.
5. 시험을 지시서 73 항목으로. AI 침공은 다음 큐 75에서 푼다(여기선 플레이어 쪽만).
## 보고
`agent/reports/REPORT_EMPTY_CITY_73B_20261208.md` + Drive 다음 빈 번호.
