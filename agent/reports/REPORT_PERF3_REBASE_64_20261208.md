# 큐 64 보고서: PERF3(3D 지도 길 굽기)를 지금 줄 위로 옮김 (2026-12-08, 클코드)

- 지시서: `agent/ORDER_PERF3_REBASE_64_20261208.md`
- 가지: `feature/perf3-rebase-64-20261208` (시작 = 큐 63 문서 가지 끝 `ae8f2d62b22375c2167d3bc01655986585fe6353`, 그 아래가 큐 61 끝 `3b58e94`)
- 코드 커밋: `92cc76ffbb34b7dae8fe633a525db5f993aa1cee` (tree `829cb80ecd674c049bfd0aca01ee26e107aaf97a`)
- 원래 가지 `feature/wm3d-bake-20261106`(끝 `dd19b39`)는 그대로 두었다. `main` push 없음.
- 지도 그림, 규칙 데이터, `worldmap_main.gd`, 엔진은 손대지 않았다. p1 exact-delta 체크포인트는 필요 없었다.

## 1. 옮긴 것과 충돌
- 원래 가지의 커밋 3개 중 코드 커밋은 `cb121b0b` 하나다(나머지 2개는 보고서, 옮기지 않음). 이것만 cherry-pick 했다.
- 충돌: **0건**. `worldmap3d/scripts/worldmap3d_root.gd`는 git이 자동으로 합쳤다(상수 2줄 + `_ready` 2줄). `worldmap_roads.gd`는 11-06 뒤로 바뀐 적이 없어 그대로 들어갔다.
- 옮긴 뒤 고친 것 2가지:
  1. `worldmap3d/maps/eastasia/baked_paths.json`을 다시 구웠다. 11-06에는 도로 13 + 바닷길 5였고 지금 규칙 데이터는 도로 100 + 바닷길 20이다. 옛 파일 그대로면 키가 달라 매번 경고를 내고 실시간 계산으로 돌아간다(느려지지 않을 뿐 빨라지지도 않는다). 새 파일: 칸 10,216개, 112KB.
  2. `tests/scripts/test_worldmap3d_baked_paths.gd`의 "도로 13 + 바닷길 5" 고정 숫자를 규칙 데이터의 개수와 비교하게 바꿨다(1줄).

## 2. 큐 26의 "조건부"가 무엇이었나
- 11-06 보고서 판정: "조건부 합격 — C-track shard 0 `[CUTIN]` 알려진 흔들림(3회째), 클코치 승인 11-06 20:15".
- 내용: PERF3 코드와 무관한 전투 컷인 길이 검사(`test_battle3d_cutin_result_toast.gd`, 4배속에서 컷인이 3.95초 이상)가 CI shard 0에서 3.935~3.966초로 떨어져 빨개졌다. PERF3가 바꾼 파일은 3D 지도 쪽 7개뿐이고 C-track은 `worldmap3d/`를 빼고 돈다.
- 지금도 남았나: 그 검사는 같은 허용값(0.05초)으로 지금도 있다(`tests/scripts/test_battle3d_cutin_result_toast.gd:23`, `:210`). 다만 큐 57~58의 최근 C-track 실행 5번에서는 이 검사가 떨어지지 않았다(57에서 한 번 떨어진 것은 다른 시험 facing_arrows). PERF3 쪽에서 풀어야 할 조건은 없다. 이 보고서 커밋의 CI 결과로 다시 확인된다.

## 3. 시작 시간 (같은 PC, 창 모드 1920×1080, `WorldMap.tscn`, 각 3번, 번갈아 실행)
| | 1번 | 2번 | 3번 | 가운데값 |
|---|---|---|---|---|
| main `39de4c2` 화면 뜰 때까지 | 14,587 ms | 14,498 ms | 14,370 ms | **14,498 ms** |
| 새 가지 화면 뜰 때까지 | 10,302 ms | 10,076 ms | 10,098 ms | **10,098 ms** |
| main 도로 + 바닷길 계산 | 3,624 + 1,610 | 3,603 + 1,583 | 3,586 + 1,593 | 5,186 ms |
| 새 가지 도로 + 바닷길 | 689 + 201 | 672 + 197 | 677 + 207 | 869 ms |

- 줄어든 시간: **약 4.4초**(14.5초 → 10.1초).
- 지시서 목표 "13.1초 → 9.1초 수준"과 숫자가 다른 까닭: 11-06 뒤로 성과 길이 늘어 양쪽 다 1초쯤 길어졌다. 줄어든 폭은 11-06(3.9초)보다 크다.
- 재는 법은 11-06과 같다(PERF2 드라이버, 저장소 밖). 새 가지는 main보다 큐 59~61이 앞서 있다(성 1곳, 길 1개 더 많음).
- 창을 띄워 쟀다. 헤드리스는 재지 않았다.

## 4. 시험
- 3D 시험 13개(Verify WorldMap3D가 도는 것) 로컬 통과: `[BAKED_PATHS] checks=513 failures=0`, `[WM3D_ROADS] checks=172 failures=[]`, `[HUD_LAYOUT_3D] 578`, `[WM3D_COLOR_PARITY] 91`, `[WM3D_MEM_PROBE] 37`, `[WM3D_PRODUCTION] 28`, `[BANNER_CLICK] 16`, `[WM3D_HUD_MENU] 7`, `[FACTION_PALETTE_3D] 4`, 나머지 4개 exit 0.
- `[BAKED_PATHS]`가 보는 것: 구운 칸이 실시간 계산과 칸 하나까지 같음(도로 8,173칸, 바닷길 2,043칸), 성을 한 칸 옮기거나 길을 하나 빼면 실시간 계산으로 돌아감, 파일이 없어도 같은 결과, 지금 입력으로 다시 구우면 커밋된 파일과 같음.
- 정적 검증기 73개 통과. `git diff --check` 통과.
- C-track 전체는 로컬에서 다시 돌리지 않았다(C-track은 `worldmap3d/`를 빼고 돌고, 이 큐는 그 밖을 건드리지 않았다). CI로 확인한다.

## 5. 앞으로 지켜야 할 것
- 성 위치(`markers.json`), 길·바닷길(`rule_data_eastasia.json`), 높이 자료를 바꾸는 큐는 아래 명령으로 다시 구워 같이 커밋해야 한다. 잊으면 `[BAKED_PATHS]` d 검사가 빨개진다.
  `godot --headless --path . --script res://tools/bake_worldmap3d_paths.gd`
- 큐 66(재야)처럼 장수만 바꾸는 큐는 해당 없다.

## 6. 앞 큐 CI (이 글을 쓸 때)
```
47891753230	ae8f2d6	Verify C-track refactor	in_progress	
47891212775	3b58e94	Verify C-track refactor	in_progress	
47889611601	0486451	Verify C-track refactor	in_progress	
47886733398	ca11cc9	Verify C-track refactor	completed	success
47886733396	ca11cc9	Verify WorldMap3D	completed	success
47882554349	39de4c2	Verify C-track refactor	completed	success
```

## 7. 남은 것
- 최종 합격은 김작 F6(화면·동작이 지금과 같은지, 시작이 빨라졌는지).
- 지시서는 "끝나면 멈추고 기다린다"였지만 밤샘 규칙 2에 따라 큐 65로 넘어간다.
