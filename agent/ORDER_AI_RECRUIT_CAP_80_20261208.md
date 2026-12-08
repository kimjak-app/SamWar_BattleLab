기준 화면: F6 → 새 게임 → 몇 턴 지나도 AI 성 주둔이 상한(5, 예외 성 6)을 넘지 않는다. 플레이어(한성)는 지금처럼 상한을 넘어 등용할 수 있다.
합격 기준: 시험 통과, CI 6/6. 최종 합격은 김작 F6.

# 큐 80 — AI만 등용 때 주둔 상한을 지킨다 (2026-12-08, 클코치)

근거: 김작 12-08 19:01 "324·325 네 가지 모두 추천대로"(Drive 327 록비서). 바꾸는 것은 1번뿐: AI만 상한 지킴. 나머지(발해 2명 상경 용천부 그대로, 장사 3명 그대로, 한성 5명·경주 4명 그대로)는 지금 main 그대로다.
가지: `feature/ai-recruit-cap-80-20261208`, 시작 = 79 끝(79가 main이면 main). `main` push 금지.
## 할 일
- tuning에 `recruit.ai_respect_garrison_cap` 1 추가. 플레이어는 `respect_garrison_cap` 0 그대로.
- AI 등용(74 `ai_officer_turn.gd`)과 AI 검사(`recruit_block_reason`)는 새 값을 본다.
## 시험
3턴 뒤 상한을 넘은 AI 성 0곳(325에선 14곳), 1턴 AI 등용 세력 수 표, 한성 플레이어 상한 초과 등용 그대로, 발해 검사 제외 그대로.
## 보고
`agent/reports/REPORT_AI_RECRUIT_CAP_80_20261208.md` + Drive 다음 빈 번호. 끝나면 81.
