기준 화면: F6 → 월드맵 장수 창에서 이순신·정도전·광개토대왕·도림·관우·장비·노부나가·겐신·권율이 공식 상반신 그림으로 보인다.
합격 기준: 시험 통과, CI 6/6. 최종 합격은 김작 F6.

# 큐 61b — 옛 그림을 읽는 9명의 초상 필드 고치기 (2026-12-08, 클코치)

근거: 클코드 289 ㉮, 록비서 292 동의, 클코치 승인(APPROVALS 12-08 04:00).
가지: `feature/portrait-fields-61b-20261208`, 시작 = 지금 하던 큐(65)가 끝난 가지 끝. 65가 막혔으면 64 끝. `main` push 금지.

## 할 일
1. `hero_definition_registry.gd`: 8명(이순신, 정도전, 광개토대왕, 도림, 관우, 장비, 노부나가, 겐신)의 `portrait_image`를 비운다. 권율의 `portrait_path`를 `korea_kwon_yul.png`로.
2. `tests/fixtures/hero_reg119/baseline.json` 기대값을 같이 바꾸고 이유를 적는다.
3. 전투 화면이 `portrait_image`를 쓰는 곳을 찾아 목록을 적고, 그곳도 공식 512를 읽는지 확인. 컷인·current_actor(768×1024) 그림은 범위 밖이라 그대로.
4. 옛 파일(`assets/web_battle/portraits/*`, `korea_gwon_yul.png`)은 지우지 않는다. 읽는 곳이 0이 되면 보고서에 목록만.
## 시험
등록 장수 전원: 화면 초상 도우미가 돌려주는 경로 = `assets/heroes/portraits/<폴더>/<폴더>_<id>.png`(예외 있으면 목록).
## 보고
`agent/reports/REPORT_PORTRAIT_FIELDS_61B_20261208.md` + Drive 다음 빈 번호. 끝나면 66으로.
