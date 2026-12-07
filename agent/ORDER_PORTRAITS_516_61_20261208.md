기준 화면: F6 → 새 게임 → 월드맵·성 창·전투에서 등록 장수 전원이 초상을 가진다. 이순신·조조·관우 등 42명은 상반신 공식 그림으로 바뀌어 있다.
합격 기준: 아래 시험 통과, CI 6 shard 초록, 표 2개. 최종 합격은 김작 F6.

# 큐 61 — 게임용 512 공식 초상 516장 반영 (2026-12-08, 클코치)

근거: Drive 253·254(록비서), 김작 12-07 14:55 "42명도 공식 폴더 그림으로 바꿔". 새로 그리는 것 없음, 크레딧 없음.
가지: `feature/portraits-516-61-20261208`. 시작은 60 가지 끝(60이 main이면 main). `main` push 금지.

## 1. 원본
- Drive `EASTWAR_장수초상화/게임용_512/` (폴더 id `1IlNDRCZ3d63gRwx-RP5QYlF9iMKYuZ64`): `게임용_512_516명_part1_china.zip`, `part2_korea.zip`, `part3_japan_북방.zip`, `mapping.csv`. 김작 PC의 Drive 동기화 폴더에서 읽는다. 받지 못하면 멈추고 Drive에 요청 파일을 올린다.
- 이미 512×512 RGB ≤1MB다. 다시 자르지 않는다. 2K 원본은 저장소에 넣지 않는다.

## 2. 넣는 범위
- **등록된 장수의 초상만** 넣는다(main + 58·59·60 등록분). 아직 등록 안 된 장수(큐 63 재야 50명)의 파일은 이 큐에서 넣지 않는다 — 63에서 넣는다.
- 42명 교체(254 3절 목록): 기존 파일을 공식 그림으로 덮어쓴다. 파일 경로는 그대로.
- 일반무장(g255_*): 58에서 등록된 29명 등.
- 북방 일반무장 접두어: 254 4절 (1) 표 그대로 확정(요·금·서하·위구르 = china, 돌궐 steppe, 몽골 mongol, 청 manchuria, 토번 tibet).
- 권율: 코드는 `kwon_yul` id로 `assets/web_battle/portraits/kwon_yul_portrait.png`를 읽는다(`worldmap_hero_portrait_helper.gd` 19줄). `korea_kwon_yul.png`를 `assets/heroes/portraits/korea/`에 넣고, 기존 `korea_gwon_yul.png`를 읽는 곳이 있으면 목록만 보고서에 적는다(지우지 않음).
- 도쿠가와 이에야스: `japan_tokugawa_ieyasu.png`를 넣는다.

## 3. 시험 `test_portraits_516_61.gd`
- 등록 장수 전원: 초상 파일 존재, 512×512, ≤1MB, 이름 규칙 `<폴더>_<hero_id>.png`.
- 42명 파일의 해시가 mapping.csv의 공식 그림과 같다.
- 저장소에 2K(가로 > 512) 그림이 새로 들어가지 않았다.
- 저장소 크기 증가를 보고서에 적는다(MB).

## 4. 하지 않는 것
초상 외 데이터, `worldmap_main.gd`, 엔진, 컷인 그림.

## 5. 보고
표 1: 넣은 장수 수(교체 42 / 새로 / 그대로), 표 2: 접두어별 장수 수. `agent/reports/REPORT_PORTRAITS_516_61_20261208.md` + Drive 다음 빈 번호. 끝나면 큐 63(조사)으로 넘어간다.
