기준 화면: F6 → 새 게임 → 월드맵. 새 34세력이 채비서 310 색으로 칠해지고, 이웃 세력끼리 한눈에 구분된다. 기존 13세력 색은 그대로.
합격 기준: 시험 통과, CI 6/6 + Verify WorldMap3D. 최종 합격은 김작 F6.

# 큐 62 — 세력 색 34개 확정 (2026-12-08, 클코치)

근거: 김작 12-08 00:17 "세력 색은 코치들이 최종, 미리 승인"(Drive 266). 채비서 310 수정안, 클코치 독립 계산(47색 중 새 색 포함 쌍 최저 8.10, 서량–토번), 록비서 검사(280 기준). 록비서가 반대 파일을 올리면 이 큐는 멈춘다.
가지: `feature/faction-colors-62-20261208`, 시작 = 줄 A 마지막 완료 가지 끝. `main` push 금지.

## 할 일
1. `worldmap3d/maps/eastasia/map_config.json` `territory.faction_palette`에서 아래 34키만 바꾼다. 기존 13키는 손대지 않는다. `faction_palette_temporary` 표시에서 이 34개를 뺀다.
2. 2D 지도·성 창·전투 제목 등 세력색을 읽는 곳이 같은 표를 읽는지 확인(따로 표가 있으면 목록만, 고치지 않음).
3. 시험: 34키 값 일치, 13키 불변, 임시 표시 0, 2D·3D 팔레트 일치, 47색 전체 쌍 최저 ≥ 8(예외: 고정 13색끼리 백제–고구려, 오다–촉).

| faction_id | HEX | faction_id | HEX | faction_id | HEX |
|---|---|---|---|---|---|
| gaya | #89D1FA | goryeo | #19EBFA | balhae | #0040BF |
| tamna | #5C15D7 | taebong | #464279 | hubaekje | #2A86A8 |
| gongsun_zan | #99A811 | jurchen_jin | #11A86B | nanman | #86BFB4 |
| southern_han | #737942 | gokturk | #7B9C6D | dong_zhuo | #434A00 |
| ming | #307972 | xiliang | #0A6159 | xixia | #00D7C1 |
| sun_jian | #69BF7A | song | #BABF86 | wuge | #0A610A |
| wuyue | #2FFA19 | liao | #5A6118 | gongsun_du | #9FE2CE |
| yuan_shao | #19FACD | uyghur | #CCE200 | liu_biao | #64FA82 |
| zhang_jiao | #00D715 | qing | #8ECB33 | tibet | #004A3B |
| han | #12B412 | takeda | #CB33C6 | date | #6D1B52 |
| mori | #6D3F1B | uesugi | #E29FCC | chosokabe | #FA64C8 |
| hojo | #903D3A | | | | |

## 보고
`agent/reports/REPORT_FACTION_COLORS_62_20261208.md`(전체 쌍 최저·이웃 쌍 최저 표, 스크린샷 1장) + Drive 다음 빈 번호.
