기준 화면: F6 → 새 게임 → 월드맵 깃발에 조선·고구려·신라·백제는 자기 문양이, 나머지 세력은 지금처럼 중립 기본형에 세력색이 보인다.
합격 기준: 시험 통과, CI 6/6 + Verify WorldMap3D. 최종 합격은 김작 F6.

# 큐 67 — 세력 문양 뼈대 + 첫 4종 (2026-12-08, 클코치)

근거: 김작 12-08 01:37 "코치 셋이 정해서 큐로, 미리 승인"(Drive 278), 채비서 281, 록비서 282. 구조는 Drive 157·158.
가지: `feature/crest-a-67-20261208`, 시작 = 줄 A 마지막 완료 가지 끝. `main` push 금지.

## 1. 데이터 (157·158 구조)
- `data/worldmap/crest_catalog.json`: 문양 id → 게임용 그림 경로.
- `data/worldmap/faction_crest_assignment.json`: 세력 id → 문양 id. 없으면 `neutral_default`.
- 한 세력 문양은 모든 시나리오에서 같다. 배정은 이 파일 한 줄로 바꾼다. 저장 호환(저장본에 문양 없음).
## 2. 그림 4종
- 원본: Drive `EASTWAR_세력문양/161_채비서_세력문양_4종정교화.png`(김작 PC 동기화 폴더).
- 네 문양을 투명 배경 낱장으로 잘라 `assets/worldmap/crests/crest_<id>.png` 256×256과 64×64로 넣는다(id: joseon_pine_moon, goguryeo_samjogo, silla_crown, baekje_lotus).
- 배경이 깨끗하게 안 빠지면(테두리 얼룩·글자 섞임) **멈추지 말고** 4종 그림은 넣지 않은 채 뼈대만 올리고, 잘라 본 결과를 Drive에 올려 채비서에게 낱장 PNG를 요청한다.
- 시안 PNG 원본은 저장소에 넣지 않는다.
## 3. 화면
지금 깃발 그리는 곳 한 곳에서 catalog를 읽는다. 첨두군기(E) 바탕은 이번 범위 아님.
## 4. 시험 `test_crest_a_67.gd`
배정 파일 읽기, 미배정 = 중립, 4종 경로 존재(넣었을 때), 2D·3D가 같은 배정을 읽음, 저장 호환.
## 5. 보고
`agent/reports/REPORT_CREST_A_67_20261208.md` + Drive 다음 빈 번호.
