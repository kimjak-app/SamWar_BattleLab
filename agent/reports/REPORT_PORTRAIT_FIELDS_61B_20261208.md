# 큐 61b 보고서: 옛 그림을 읽던 9명의 초상 필드 고치기 (2026-12-08, 클코드)

- 지시서: `agent/ORDER_PORTRAIT_FIELDS_61B_20261208.md` (Drive 289 ㉮, APPROVALS 12-08 04:00)
- 가지: `feature/portrait-fields-61b-20261208` (시작 = 큐 65 가지 끝 `2584b3765d42a16c5bd038f1c3eb5038e4ccba7f`)
- 코드 커밋: `c28174877e79c7aad2ece86eab4ccc51d0698f9b` (tree `b786173502ad35de16c78455d3359ffa3c106b22`)
- 그림 파일은 지우지도 바꾸지도 않았다. `worldmap_main.gd`, 엔진, 컷인, current_actor 그림은 손대지 않았다.
- **지시서보다 넓게 고친 것 1가지**(2절): 경로가 없던 34명에게 공식 그림 경로를 적었다. 이것 없이는 기준 화면이 나오지 않는다.

## 1. 지시서대로 한 것
| 장수 | 바꾼 필드 | 전 | 후 |
|---|---|---|---|
| 이순신, 정도전, 광개토대왕, 도림, 관우, 장비, 노부나가, 겐신 | `portrait_image` | `assets/portraits/<옛이름>_portrait.png` | 빈 값 |
| 권율 | `portrait_path` | `…/korea/korea_gwon_yul.png` | `…/korea/korea_kwon_yul.png` |
- `tests/fixtures/hero_reg119/baseline.json`의 같은 필드 기대값을 같이 바꿨다. 이유는 `tests/scripts/test_hero_register_119.gd` 머리 주석에 적었다.

## 2. 더 고친 것: 경로가 없던 34명
- 사실: 옛 44명 중 34명은 `portrait_path`가 없었다. 초상 도우미는 그런 장수의 그림을 "세력 이름 → 폴더" 표로 찾는다(`scripts/worldmap_hero_portrait_helper.gd:30`, `:67`). 그 표에는 옛 세력 13개만 있다.
- 실제 게임에서는 장수의 세력이 성 주인으로 바뀐다. 그래서 `portrait_image`만 비우면:
  - 이순신, 정도전: 세력이 `player` → 표에 없음 → **초상이 안 나온다**
  - 겐신: 세력이 `uesugi`(큐 58에서 생김) → **초상이 안 나온다**
  - 다케다 신겐: 세력이 `takeda` → 이 큐 전부터 **이미 초상이 안 나오고 있었다**(새 게임에서 확인)
- 고친 방법: 34명 모두 `portrait_path`에 공식 그림 경로(`assets/heroes/portraits/<폴더>/<폴더>_<id>.png`)를 적었다. 나머지 214명과 같은 방식이다. 도우미 코드는 고치지 않았다.
- 34명: 이순신, 정도전, 광개토대왕, 을지문덕, 도림, 김춘추, 김유신, 장보고, 의자왕, 계백, 흑치상지, 항우, 범증, 조조, 순욱, 곽가, 제갈량, 관우, 장비, 손책, 주유, 여몽, 노부나가, 다케다 신겐, 도요토미 히데요시, 겐신, 시마즈 요시히로, 고니시 유키나가, 도쿠가와 이에야스, 혼다 마사노부, 혼다 타다카츠, 징기스칸, 수부타이, 제베.
- baseline의 이 34명 기대값에도 같은 경로가 들어갔다.
- 결과: 새 게임에서 등록 장수 248명 전원이 공식 그림을 읽는다. 예외 0명. 다른 세력에 편입돼도 같은 그림이 나온다.

## 3. 전투 화면이 초상을 읽는 곳 (고치지 않음, 목록만)
| 곳 | 읽는 그림 | 공식 512인가 |
|---|---|---|
| `portrait_image` 필드 | 읽는 곳은 초상 도우미 하나뿐이다(월드맵). 전투 코드는 이 필드를 읽지 않는다 | 해당 없음 |
| 전투 "지금 행동하는 장수" 창 (`battle_current_actor_hud_controller.gd:258`, `battle3d_hero_data_reader.gd:36`) | `assets/heroes/portraits/current_actor/<나라>/<나라>_<id>.png` (768×1024) | 아니다. 범위 밖 |
| 컷인 등록부 (`scripts/ui/cutin/korea_mvp_hero_cutin_registry.gd:118`) | `korea_<id>.png` → `japan_<id>.png` → 옛 `web_battle` 파일 순 | korea·japan 장수는 공식 512를 읽는다 |
| 엔진 `scripts/battle_web_import_test.gd` | `assets/web_battle/portraits/`의 이순신·정도전·관우·장비 등 옛 그림 | 아니다. 엔진은 수정 금지 파일이라 그대로 |

## 4. 옛 파일 (지우지 않음)
| 파일 | 지금 읽는 곳 |
|---|---|
| `assets/heroes/portraits/korea/korea_gwon_yul.png` | **0곳** (시험이 파일이 남아 있는지만 본다). 컷인 `korea_gwon_yul_cutin.png`는 다른 파일이고 그대로 쓴다 |
| `assets/web_battle/portraits/`의 광개토대왕·도림·노부나가·겐신 | 코드에서 이름으로 읽는 곳 0곳(컷인 등록부가 korea·japan 그림이 없을 때만 찾는 마지막 후보) |
| `assets/web_battle/portraits/`의 이순신·정도전·관우·장비 | 엔진 `scripts/battle_web_import_test.gd` |

## 5. 시험
- `[PORTRAIT_FIELDS_61B] checks=10 failures=[]` (새 시험, 실제 새 게임, C-track 목록에 추가): `portrait_image`가 남은 장수 0, 248명 전원 `portrait_path` = 공식 파일, 실제 게임 상태로 읽어도 공식 파일이고 불러와지며 sha256이 공식 그림과 같음, 세력이 바뀌어도 같은 파일, 옛 파일 9장이 남아 있음.
- `[PORTRAITS_516_61] checks=8 failures=[]`: 예외 목록을 없앴다(예외 0명).
- `[HERO_REG119] 41`, `[HERO_LORDS_55] 61`, `[MASAMUNE_57] 21`, `[AIZU_57B] 18`, `[FACTIONS_211_58] 37`, `[YANGMANCHUN_59] 15`, `[FOUNDERS_60] 24`, `[OFFICER_PICKER_65] 63` — 실패 0.
- 정적 검증기 73개 통과. `git diff --check` 통과. 로컬 전체는 다시 돌리지 않았다(CI로 확인).

## 6. 남은 것
- 최종 합격은 김작 F6: 월드맵 장수 창에서 9명이 공식 상반신 그림으로 보이는지. 다케다 신겐도 이제 나온다.
- 다음: 큐 66(재야 53명).
