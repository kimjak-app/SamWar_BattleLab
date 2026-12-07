# 큐 60 보고서: 세력을 세운 5명 등록·배치 (2026-12-08, 클코드)

- 지시서: `agent/ORDER_FOUNDERS_60_20261208.md`, 밤샘 규칙 2(12-08 02:00)
- 가지: `feature/founders-60-20261208` (시작 = 큐 59 가지 끝 `ca11cc94aa8d3c895e4791e63625c8f07865bf7b`)
- 코드 커밋: `c3be0dfcff39eaaa615cf7c547f3dc9d58344354` (tree `74762e33d89ef5c0a010527619185299e2c6a5a6`)
- CI: 이 보고서 커밋에서 C-track이 돈다. 결과는 다음 큐 보고서에 적는다.
- 앞 큐 CI: 큐 58 코드 `9ca81d7` run 47882499493 **6/6 초록**, 큐 58 보고서 `39de4c2` run 47882554349 **초록**, Verify WorldMap3D 47882499121 초록. 큐 59 보고서 `ca11cc9` run 47886733398은 이 글을 쓸 때 도는 중(WorldMap3D 47886733396 초록).
- `worldmap_main.gd`와 엔진은 고치지 않았다. `tools/p1_exact_delta.py` 통과. 새 effect_type 0개.
- 멈추고 물은 것은 없다. 역할 한글 이름은 모두 기존 id에 있었다.

## 1. 등록 값 (모두 stats_approved true, 충성 100)
| hero_id | 이름 | 한자 | 등급 | 지휘/무력/지력/정치 | 병종 | 역할 (id) | 육전/수전 |
|---|---|---|---|---|---|---|---|
| `seon_deok` | 선덕여왕 | 善德女王 | A | 86/40/94/96 | archer | 지휘·지원 (commander / support) | 0.90/0.80 |
| `nurhaci` | 누르하치 | 努爾哈赤 | S | 95/90/82/86 | cavalry | 지휘·기동 (commander / mobile) | 1.25/0.70 |
| `hong_tai_ji` | 홍타이지 | 皇太極 | A | 90/84/88/90 | gunner | 지휘·원거리 (commander / ranged) | 1.15/0.70 |
| `aguda` | 아골타 | 完顔阿骨打 | A | 94/90/84/80 | cavalry | 지휘·선봉 (commander / vanguard) | 1.25/0.65 |
| `li_yuan_hao` | 이원호 | 李元昊 | A | 90/86/82/88 | cavalry | 지휘·돌격 (commander / assault) | 1.15/0.65 |

## 2. 고유 특기 (action_cost 1, hp_condition null)
| 장수 | 특기 | effect_type / target_mode | range/radius/power/momentum/duration | 설명문(같은 유형의 기존 문장) |
|---|---|---|---|---|
| 선덕여왕 | 여근곡 | prediction_debuff / single_enemy | 4/0/0/3/1 | 적 이동력 -2·공격 저하 |
| 누르하치 | 사르후 | team_command / self_area | 0/3/0/4/2 | 자신 중심 반경 3 아군 공격·이동·기세 획득 상승 |
| 홍타이지 | 홍의포 | gunner_volley / enemy_line | 3/0/88/3/0 | 직선 관통 사격·방어 무시 |
| 아골타 | 맹안모극 | mounted_team_buff / self_area | 0/2/0/3/2 | 자신 중심 반경 2 아군 이동·측후방 피해 상승 |
| 이원호 | 대하칭제 | team_buff / self_area | 0/2/0/3/2 | 자신 중심 반경 2 아군 공격·방어 상승 |

- 설명문은 지시서에 없어서 같은 effect_type의 기존 장수 문장을 썼다(조조, 노부나가, 고연무, 오쿠보 다다요 등). 실제 효과는 effect_type과 숫자가 정한다. 다른 문장을 원하면 알려 달라.
- cutin_line 5개는 roster 원본에 넣었다. 지금 코드는 cutin_line을 읽지 않는다.

## 3. 초상 (게임용_512_추가6명.zip, 512×512 RGB 그대로)
| 장수 | 저장소 파일 |
|---|---|
| 선덕여왕 | `assets/heroes/portraits/korea/korea_seon_deok.png` |
| 누르하치 | `assets/heroes/portraits/manchuria/manchuria_nurhaci.png` |
| 홍타이지 | `assets/heroes/portraits/manchuria/manchuria_hong_tai_ji.png` |
| 아골타 | `assets/heroes/portraits/china/china_aguda.png` (zip의 `manchuria_aguda.png`를 이름만 바꿈) |
| 이원호 | `assets/heroes/portraits/china/china_li_yuan_hao.png` |

## 4. 배치
| 성 | 태수 (전 → 후) | 주둔 (후) | 빠진 사람 |
|---|---|---|---|
| 허투알라 (청) | 양고리 → 누르하치 | 누르하치, 홍타이지, 양고리, 페이잉동, 안페양고 | 없음 (3 → 5) |
| 회령 (금) | 완안종한 → 아골타 | 아골타, 완안종한, 완안종망, 완안누실열, 완안희윤(g) | 완안은술가(g) |
| 흥경 (서하) | 이덕명 → 이원호 | 이원호, 이덕명, 양태후, 몰장악방, 야리왕영(g) | 임득경(g) |
| 경주 (신라) | 김춘추 → 선덕여왕 | 선덕여왕, 김춘추, 김유신, 장보고, 문무왕 | 김인문 |

- 성 값(병력·금·식량)은 바꾸지 않았다. 네 성 모두 상한 5명 그대로다.
- 빠진 3명은 등록은 그대로이고, 정의의 성 필드와 배치 id를 비웠다. 새 게임에서 어느 성에도 없고 런타임 상태도 없다(큐 55의 "성 없는 군주"와 같은 방식). 큐 66에서 재야가 된다.

## 5. 합계
| | 전 (큐 59) | 후 |
|---|---|---|
| 주인 있는 성 / 빈 성 / 세력 | 56 / 9 / 47 | 56 / 9 / 47 |
| 등록 | 243 | 248 |
| 주둔 | 243 | 245 (+5, -3) |
| 주둔 없는 등록 장수 | 0 | 3 |
| 고유 특기 수 | 214 | 219 |

## 6. 기대값을 바꾼 시험
- 합계 숫자(등록 243 → 248, 주둔 243 → 245, 특기 214 → 219)를 쓰는 시험 9개와 검사기 6개.
- `test_factions_211_58.gd`: 회령·흥경의 태수와 주둔 5명을 4절 표로.
- `test_hero_register_119.gd`: 김인문은 "성 없음"이 맞는 값(119명 중 이 한 명만).

## 7. 시험
- `[FOUNDERS_60] checks=24 failures=[]` (새 시험, C-track 목록에 추가).
- 다시 돌린 것: `[YANGMANCHUN_59] 15`, `[FACTIONS_211_58] 37`, `[PLACEMENT_A] 130`, `[HERO_LORDS_55]`, `[HERO_REG119] 41`, `[MASAMUNE_57]`, `[AIZU_57B]`, `[FACTION_NAMES_56]`, `[START_STOCK_54]`, `[CITIES65_PREVIEW]`, `[STRATEGIC_INCOME]`, 세력색 2개 — 모두 실패 0. 정적 검증기 73개 통과. `git diff --check` 통과.
- `test_hero_register_119.gd`는 함께 돌릴 때 저장 파일이 겹쳐 한 번 실패했고, 단독으로 통과했다.
- 로컬 전체 350개는 다시 돌리지 않았다(CI로 확인).

## 8. 남은 것
- 최종 합격은 김작 F6: 허투알라 "청" 태수 누르하치, 회령 "금" 태수 아골타, 흥경 "서하" 태수 이원호, 경주 "신라" 태수 선덕여왕.
- 다음은 큐 61(초상 516). 이 가지 끝에서 시작한다.
