# 큐 53 보고 — 월드맵 결함 4건 (2026-11-29, 클코드)

브랜치 `feature/worldmap-bugs-53-20261129` (바탕 main `6ef2abc`), 코드 커밋 `94e0e41` + 시험 자리 고침(아래 4절).

## 0. 한 줄 결과
| 항목 | 결과 |
|---|---|
| A 깃발 클릭 | **고침** |
| B 세력색 (34세력) | **고침** — 21세력은 **임시색**(데이터에 표시) |
| C 1280×720 성 내부 창 | **고치지 않음** — 원인 확인, 승인요청 191 → (다) 보류 (김작 20:44, APPROVALS 20:55) |
| D 턴 버튼이 오른쪽 패널 가림 | **고치지 않음** — 같은 결정 |

지시서 기준 화면 1·2는 맞췄고, 3·4는 그대로다. 5(52 도구로 다시 잰 값)는 1·2만 바뀌었다.
창 배치, 턴 버튼, 성 내부 창, 프로젝트 stretch 설정은 바꾸지 않았다. `worldmap_main.gd`도 바꾸지 않았다(p1 체크포인트 없음).

**확인이 필요한 것 하나:** 캡처 도구(`tools/worldmap_capture.gd`)에 진단용 `--stretch` 선택지가 들어 있다. 그 도구 실행 안에서만 화면 늘리기를 켜는 것이고 게임과 `project.godot`에는 영향이 없다(192 실험을 다시 만들 수 있게 남겼다). 197의 "stretch는 한 줄도 넣지 않는다"에 이것도 해당하면 말해 주면 뺀다.

## 1. A 깃발 클릭
- `worldmap3d/scripts/worldmap_city_banner.gd`: 깃발의 화면 사각형 3개(몸통·이름판·병력판)를 주는 `screen_rects(camera)`, `screen_hit(camera, point)`.
- `worldmap3d/scripts/worldmap3d_root.gd`: `banner_at(screen_point)` — 그 점을 덮는 깃발 가운데 카메라에 가장 가까운 것의 성. `_on_select`가 이것을 먼저 묻고, 없으면 지금처럼 땅의 영토(`screen_to_ground` → `region_at`)로 고른다.
- 시험 `tests/scripts/test_worldmap3d_banner_click.gd`: `[BANNER_CLICK] checks=16 failures=[]`. 지도 카메라의 실제 왼쪽 클릭 경로로 누른다.
  - 한성·사비 깃발 몸통 가운데, 세 줌: 가운데·가까운 줌에서 자기 성. 가장 먼 줌에서는 "그 점의 앞 깃발"과 선택이 같은지 본다.
  - 가운데 줌에서 화면의 모든 깃발: 선택 = 그 점의 앞 깃발.
  - 깃발 밖 땅: 영토의 성(전과 같음).
  - 가장 먼 줌에서 겹친 두 깃발: 겹친 곳 → 카메라에 가까운 깃발.

### 52 깃발 도구로 다시 잰 15구간 (1920×1080, 몸통 가운데를 눌렀을 때 자기 성이 아닌 깃발)
| 구간 | 줌 | 고치기 전 (52 보고서 5절) | 고친 뒤 |
|---|---|---|---|
| 한반도 남부 | 먼 | 한성→철원, 사비→한성, 경주→명주, 고령→상주, 전주→한성 | 고령 1개 |
| 〃 | 가운데 | 한성→철원, 사비→한성, 고령→상주, 전주→사비 | 없음 |
| 〃 | 가까이 | 한성→평양, 고령→벽진, 전주→사비 | 없음 |
| 기나이 | 먼 | 교토→기타오미, 오사카→기타오미 외 | 기타오미 1개 |
| 〃 | 가운데 / 가까이 | 교토→기타오미, 오사카→교토 / 고후→히타치 | 없음 / 없음 |
| 중원 북부 | 먼 | 낙양·허창·개봉→업성, 업성·복양→기주 | 없음 |
| 〃 | 가운데 / 가까이 | 허창→개봉, 개봉→업성 외 / 업성·복양→기주 | 없음 / 낙양 1개 |
| 옆 이동 평양·한성·사비 | 먼 / 가운데 / 가까이 | 한성→철원, 사비→한성 / 〃 / 평양→허투알라, 한성→철원 | 없음 / 없음 / 없음 |
| 옆 이동 교토·오사카 | 먼 / 가운데 / 가까이 | 교토→기타오미, 오사카→기타오미 또는 교토 | 없음 / 없음 / 없음 |

남은 3개의 이유:
- 고령, 기타오미(가장 먼 줌): 몸통 가운데가 더 앞(카메라 쪽) 깃발에 덮여 있다. 규칙대로 앞 깃발이 잡힌다.
- 낙양(가까운 줌): 이 구간에서 낙양 깃발 몸통 가운데가 화면 밖이다. 고치기 전에도 화면 밖이었는지는 52 표에 따로 적혀 있지 않다.

깃발 도구의 판정(`tools/worldmap_capture_flags.gd` `city_at`)도 지도와 같은 `banner_at`을 먼저 묻게 바꿨다.

## 2. B 세력색
- 실제 원인은 둘이었다.
  1. 색 표에 13세력만 있었다(지시서의 사실).
  2. 3D 지도가 규칙 데이터의 13세력만 세력으로 쳐서, 그 밖의 주인은 받아들이지 않았다(`unmapped_owners`). 색만 넣어서는 회색이 그대로였다.
- 고친 것:
  - 색 표는 `worldmap3d/maps/eastasia/map_config.json`의 `territory.faction_palette` 한 곳이다(34색).
  - `worldmap3d_root.gd`: 색 표에만 있는 세력도 세력으로 넣는다.
  - `scripts/worldmap_city_marker.gd`: 2D `OWNER_COLORS`가 같은 표를 읽는다(전에는 따로 적힌 13색).
- **임시색 21개**: `tools/make_faction_palette_temp.py`가 만든다. 세력 ID 해시에서 색상을 정하고, 이웃 세력(각 성에서 가까운 4성의 주인)과 색상 각도 30° 이상이 될 때까지 옮긴다. 회색 없음(채도 0.62~0.81). 기존 13색은 건드리지 않는다. 다시 돌려도 같은 표가 나온다.
  - 표시: `territory.faction_palette_temporary`(21개 목록)와 `_palette_temporary_note`.
  - 목록: balhae, date, dong_zhuo, gaya, gokturk, gongsun_zan, hojo, hubaekje, liu_biao, ming, mori, qing, song, sun_jian, taebong, takeda, tibet, uesugi, wuyue, yuan_shao, zhang_jiao.
  - 한계: 이웃이 아닌 세력끼리는 색이 비슷할 수 있다(예: 녹색 계열이 여럿). 보기 좋은지는 판단하지 않았다. 록비서 색 표와 김작 확인 뒤에 바꾼다.
- 시험 두 개로 나눴다.
  - `tests/scripts/test_worldmap_faction_palette.gd` (C-track): `[FACTION_PALETTE] checks=4 failures=[]`. 배치 A의 34세력 가운데 색이 없는 세력이 있으면 실패, 회색에 가까운 세력색(채도 0.35 미만)이 있으면 실패, 2D 표 = 색 표, 임시색 목록 = 처음 13세력 밖의 21세력.
  - `tests/scripts/test_worldmap3d_faction_palette.gd` (3D 지도 workflow): `[FACTION_PALETTE_3D] checks=4 failures=[]`. 실제 3D 지도 새 게임에서 거부된 주인 0, 주인 있는 성의 깃발 몸통 = 주인 색, 주인 없는 성 = 회색.
- `tests/scripts/test_worldmap3d_color_parity.gd`는 34색에 맞게 고쳤다(78 checks 통과).
- 사진(52 도구, 상태 01, 세 해상도): Drive `198_`.

## 3. C·D — 원인과 실험 (고치지 않음)
승인요청 Drive 191에 올린 내용 그대로다.

| 해상도 | 단계 | `is_folded()` | 성 내부 창 (x, y, w, h) | 도시 상세 창 | 겹침 |
|---|---|---|---|---|---|
| 1920×1080 | 성 내부 + 도시 상세 | false | 380, 155.5, 384, 230.4 | 1251, 155.5, 301, 509 | 아니오 |
| 1600×900 | 〃 | false | 372, 129.6, 320, 192 | 939, 129.6, 301, 509 | 아니오 |
| 1280×720 | 〃 | **true** | 364, 103.7, 320, 192 | 627, 103.7, 301, 509 | **예 (57px)** |
| 1280×720 | 도시 상세 창만 닫음 | false | 364, 103.7, 320, 192 | 없음 | 아니오 |

- C 원인: 큐 43의 접힘 규칙(가운데 창과 겹치면 숨김) + 최소 폭 320. 레이어나 화면 밖 배치가 아니다.
- D 원인: `project.godot`에 `window/stretch` 설정이 없다. 패널 크기는 그대로고 화면만 작아진다.
- 도구 안 실험(`--stretch`: canvas_items, 1920×1080, 비율 유지): 턴 버튼 겹침 1600×900 28,463px² → 0, 1280×720 57,600px² → 0. 1280×720 성 내부 창 접힘 → 보임. 사진 Drive 192.
- 지금 값(고친 뒤에도 그대로, 52 도구 상태 01): 턴 버튼 겹침 1600×900 28,463px², 1280×720 57,600px².
- 결정: (다) 보류. 내일 김작 확인 기준은 194·195·197에 있다.

## 4. 검증
- 로컬(headless, 18×10 기본): 월드맵 시험 56개 통과, 3D 월드맵 시험 10개 통과, 정적 검증 73개 실패 0.
- **첫 CI `46257512451`은 shard 1·2가 실패했다(내 실수).** 3D 지도가 필요한 새 시험 두 개를 C-track 목록에 넣었는데, C-track shard는 `worldmap3d`를 import에서 뺀다(`.gdignore`). 그래서 3D 스크립트가 파싱되지 않아 시험이 300초 제한에 걸렸다. 제품 코드의 실패는 아니다.
  - 고침: 3D가 필요한 시험은 이름을 `test_worldmap3d_*`로 두어 `verify-worldmap3d.yml`이 돌린다(깃발 클릭 시험, 세력색의 3D 부분). 색 표 자체를 보는 시험만 C-track 목록에 남겼다.
  - 주의: `verify-worldmap3d.yml`은 `continue-on-error: true`라서 그쪽 시험이 실패해도 workflow 표시는 통과로 나온다. 결과는 로그의 `checks=` 줄로 확인했다(아래).
- 창 실행: 52 도구 `--flags`(15구간), `--state 01`(세 해상도), `--interior`(세 해상도).
- CI (고친 뒤, 커밋 `0350454`): C-track `46259916162` **6/6 통과**. 3D 지도 `46259916181` 로그: `[BANNER_CLICK] checks=16 failures=[]`, `[FACTION_PALETTE_3D] checks=4 failures=[]`, `[WM3D_COLOR_PARITY] checks=78 failures=[]`, 나머지 3D 시험도 failures 없음.
  - 3D 지도 로그에 `Compile Error: Identifier not found: GameAudio`가 3번 찍힌다. 이 브랜치 전의 3D 지도 실행(`46089307804`, 11-28)에는 없던 줄이다. `GameAudio`를 직접 부르는 곳은 `scripts/battle_web_import_test.gd`(전투)뿐이고 이 브랜치는 그 파일을 바꾸지 않았다. 어느 시험에서 찍히는지와 원인은 보지 않았다. 그 줄이 찍힌 뒤의 시험들도 failures 없이 끝났다.
- 하지 않은 것: 전투 쪽 시험 로컬 실행(전투 코드는 바꾸지 않았다. CI가 돈다). 깃발 도구의 다른 해상도 측정. 임시색이 보기 좋은지의 판단.

## 5. 바뀐 파일
- `worldmap3d/scripts/worldmap_city_banner.gd`, `worldmap3d/scripts/worldmap3d_root.gd`, `scripts/worldmap_city_marker.gd`
- `worldmap3d/maps/eastasia/map_config.json`, `tools/make_faction_palette_temp.py`
- `tools/worldmap_capture.gd`(`--interior`, `--stretch`), `tools/worldmap_capture_flags.gd`
- `tests/scripts/test_worldmap3d_banner_click.gd`(+uid), `tests/scripts/test_worldmap3d_faction_palette.gd`(+uid), `tests/scripts/test_worldmap_faction_palette.gd`(+uid), `tests/scripts/test_worldmap3d_color_parity.gd`
- `.github/workflows/verify-c-track.yml`
