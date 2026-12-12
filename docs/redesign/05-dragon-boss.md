# 05. 용 보스 설계 — 흑룡(검은 용)

> 스테이지 1의 유일한 보스이자 이야기의 원인. "처음부터 이야기 속에 있다가(전조) 마지막에 내려온다".
> 모든 공격은 **0.8~1.2초 자홍 예고** 뒤에만 피해를 준다. 자홍 = 위협(04 아트 디렉션).

## 1. 정체와 모습

- **정체**: 천 년을 채우지 못해 승천에 실패한 이무기가 원한을 먹고 검게 변한 용. 어머니(은실 만신)의 넋을 삼켰다.
- **모습(코드로 그림)**: 사슴뿔 머리 + 긴 S자 몸통 마디 18개 + 꼬리 지느러미. 몸은 먹빛 비늘(`#0e0c15`~`#1f2032`, M5 반복 2 — 옛 `#1b1826`~`#2b2638`. 단계마다 피부가 바뀐다: 04 §6.1), 비늘 가장자리 1px 밝은 회청, **갈기·눈·몸 균열은 자홍**(몸통 접촉 = 위협). 입 안·여의주는 자홍 코어 + 흰 심.
  - 머리 약 96×72px, 마디 지름 머리 쪽 56px → 꼬리 쪽 20px, 마디 간격 0.9u. 전체 길이 약 12u(384px) — 화면 폭의 60%.
  - 머리가 화면 밖이면 화면 가장자리에 **자홍 머리 표지**(화살표 + 작은 용 머리 아이콘).
- **소리**: 포효(저음 + 쇳소리, 합성), 몸 스치는 비늘 소리, 브레스 차지(올라가는 휘파람), 낙뢰.

## 2. 흐름

| 단계 | 시각(판 기준) | 내용 |
|---|---|---|
| 전조 | 0:00–9:45 | 03 타임라인 §5(콜드 오픈·포효·그림자·불탄 땅·불씨·도망) |
| 정리 | 9:45–10:00 | 귀신 일괄 넋 흩어짐 + 넋 구슬 전부 흡수 |
| 정적 | 10:00–10:02 | 음악 멈춤, 바람 소리만, 화면 살짝 어두워짐 |
| **등장** | 10:02–10:05 (3초) | ① 화면 위로 거대한 그림자가 원을 그리며 커짐(1.0초) ② 몸이 소용돌이치며 내려옴(1.2초) ③ 머리를 들고 포효: 방사형 충격파가 화면 귀신을 밀어내고 화면 흔들림 + 자막 "**흑룡**" 붓글씨 큰 이름(0.8초). 이 동안 플레이어는 움직일 수 있고 피해 없음 |
| 굿청 | 10:05 | 금줄 굿청(반지름 9u) 형성. 나가면 감속 + 안쪽으로 당김(피해 없음). 상단 진행 바 → 용 체력 바 |
| P1 | 100→65% | 지상 — 굽이치기 |
| 전환 1 | 65% | 1.5초 무적, 포효 + 밀어내기, 하늘로 솟구침, 하늘색이 먹구름 + 번개로 |
| P2 | 65→30% | 하늘 — 여의주 |
| 전환 2 | 30% | 1.5초 무적, 비늘이 갈라져 자홍 균열이 빛남, 굿청 9u → 7u로 좁아지며 불길(장식)로 바뀜 |
| P3 | 30→0% | 광폭 — 불타는 용 |
| 압박 | 등장 2:30 뒤 | 여의주가 차오르며 패턴 간격 15초마다 −8%(최대 −32%). 즉사 없음 |
| **처치** | HP 0 | §5 |

## 3. 패턴 (모두 예고 0.8~1.2초)

| 페이즈 | 패턴 | 예고 | 피해 | 피하는 법 |
|---|---|---|---|---|
| P1 | **몸통 돌진** — 머리가 굿청을 가로질러 직선으로 돌진, 몸이 따라옴 | 자홍 굵은 선(머리 너비) 1.0초 + 머리가 뒤로 움찔 | 접촉 18 | 선 밖으로 옆걸음 |
| P1 | **불 숨결** — 머리를 고정하고 부채꼴 브레스 1.2초 | 자홍 부채꼴(60°, 6u) 1.0초, 입 안이 밝아짐 | 틱 6×6 | 옆으로 돌아가기 |
| P1 | **꼬리 내려찍기** — 꼬리가 3번 연달아 내려찍음 | 자홍 원(반지름 1.6u) 0.9초씩, 0.35초 간격 | 22 | 원 밖으로 |
| P1 | (상시) 몸 접촉 | 몸 자체가 자홍 갈기 | 10 | 몸에 붙지 않기 |
| P2 | **여의주 탄막** — 굿청 가운데 떠오른 여의주가 회전 탄 고리 3겹(틈 있음) | 여의주가 자홍으로 0.8초 맥동 | 탄 8 | 틈 사이로 |
| P2 | **낙뢰** — 플레이어 위치를 따라 5번 | 자홍 원 1.0초(각각 예약 위치 고정) | 20 | 계속 움직이기 |
| P2 | **급강하** — 그림자 선이 그어지고 용이 하늘에서 그 선을 따라 내리꽂힘 | 자홍 그림자 띠 1.2초 | 24 | 띠 밖으로 |
| P2 | 몸이 굿청 테두리를 감싸고 돎(움직이는 벽) | 상시 자홍 갈기 | 10 | 가운데 쪽 |
| P3 | **돌진 + 숨결 콤보** | 각 예고 0.9초 | 위와 같음 | |
| P3 | **불비** — 무작위 자홍 원 12개, 3파 | 1.0초 | 16 | 빈 곳으로 |
| P3 | **똬리 조이기** — 몸으로 원을 만들고 3초 동안 좁힘, 틈 1곳 | 틈 위치 자홍 점멸 1.2초 | 접촉 10 | 틈으로 빠져나가기 |

- 소환: P1·P3에 가장자리에서 수비·달걀귀신 15~25마리(구슬·회복 공급, "쓸어버리는" 정체성 유지). P2는 소환 없음(탄막에 집중).
- 동시에 활성인 위협 패턴은 최대 2개. 예고가 겹치면 뒤 것을 0.4초 미룬다.

## 4. 체력과 길이

- 목표 전투 길이 **2:00~2:30**(P1 45초, P2 55초, P3 40초 + 전환). 체력 = 10:00 시점 봇 기대 DPS × 140초. 봇 3회 실측으로 맞춘다.
- 페이즈 경계에서 남은 피해는 넘치지 않는다(전환 연출을 반드시 보게).
- 플레이어 사망 시: 일반 패배(결과 화면). 보스전 도중 사망 위험은 "예고를 보면 피할 수 있다" 수준(쉬운 게임 방향).
- **M5 반복 1 빌드**(Q, 99 M5 반복 1):
  - 체력 `hp.base` **48000**(× 살기 배율). 짝 봇 시드 1–3 싸움 127.3 · 104.9 · 85.7초(평균 106.0초), 피해 60 · 80 · 62, 최저 체력 40 · 40 · 38, 부활 0. 무작위 시드 1–3 은 모두 처치(13:30 까지 38 · 13 · 40초 남김).
  - 밀고 당기기(`pacing.rubber`): 무당 체력 70% 이상이면 다음 패턴 쉼 ×0.7 · 이어치기 확률 ×1.3(최대 1), 40% 아래면 쉼 ×1.8 · 이어치기 없음(Rng 뽑기 자체를 건너뛰어 결정론 유지). 예고 0.8–1.2초 · 동시 2 · one_hit 는 그대로. 잘 피하는 사람에게도 위협이 있고, 몰린 사람은 숨을 쉰다.
  - 몸 접촉 유예(`body.contact_grace_sec` 1.0): 머리·마디 하나에 맞으면 1초 동안 몸 전체가 접촉 피해를 안 준다(막기·피격은 그대로). P3 머리+몸이 2.2초에 50을 쌓아 부활시키던 몰아 맞기를 없앤다.
  - 수치: 꼬리 내리찍기 22 → **18**, 낙뢰 20 → **16**(밀기에서 더 자주 오므로), 여의주 탄막 고리 3 → **4**(P2 가 가장 길고 안전했다), P2→P3 체력 경계 0.30 → **0.35**(P3 가 12–25초로 짧았다).
  - 짝 봇 싸움 길이는 시드마다 ±25% 흔들린다(짝 1–12 평균 98.5초). 데이터 `target_fight_sec` 는 옛 값 그대로.

- **M5 반복 2 빌드**(D, 99 M5 반복 2). 위 §3 표의 피해·쉼보다 이 줄과 `data/boss_heukryong.json` 이 맞다.
  - 방향: 한 방은 가볍게, 자주, 달리는 앞길을 막게. 예고 0.8–1.2초 · 동시 2 · 겹침 0.4초 미룸 · one_hit · 접촉 쉼 1초는 그대로.
  - 체력 `hp.base` 48000 → **68000**(진화 보장으로 화력이 올라 무작위 봇 싸움이 47초에 끝나는 판이 나왔다).
  - 피해: 낙하 24 → **14** · 꼬리 18 → **10** · 낙뢰 16 → **9** · 불비 16 → **10** · 여의주 8 → **4** · 돌진 접촉 18 → **12** · 숨결 틱 6 → **4** · 몸 10 → **7** · 똬리 짓누름 12.
  - 쉼 P1 1.7 · P2 **0.85** · P3 **0.4**초. `presence`: 위협이 3u 안에 1.9 / 1.2 / 0.8초 없으면 남은 쉼을 건너뛴다. `openers`: 페이즈 첫 패턴 = 돌진 · 급강하 · 똬리. P2 벽은 30초 동안 1.4u → 3.2u 로 조인다. 불비가 다른 패턴과 겹치면 원 7 → 4개.
  - 정기 42% 아래에서 용 피해 ×0.5 → 정기 0 에서 ×0.3(사람 눈에 안 보이는 도움 — 끄려면 `rubber.mercy_dmg_k`·`mercy_dmg_min_k` = 1). 최근 8초에 19 넘게 맞으면 다음 쉼 ×1.6.
  - 전환 1.5초와 싸움 첫 1초는 몸 접촉 피해가 없다. 등장 소용돌이 가운데가 무당을 초당 6u 로 따라온다(포효 얼굴이 늘 무당 옆).
  - 실측(새 프로필, 헤드리스 ×10): 짝 1–3 싸움 122.4 · 123.8 · 99.1초(평균 115.1), 피해 68 · 65 · 64, 최저 체력 26 · 42 · 39. 무작위 1–3 은 158.7 · 146.5 · 131.2초, 피해 98 · 51 · 55, 최저 체력 10 · 53 · 105. 부활 0, 13:30 까지 47–106초 남김. 위협이 3u 안에 있는 시간 82–97%, 가장 긴 조용한 틈 0.17–1.88초(검사 한도 3.5초, `dragon_log_check.py --quiet-max`).

- **M5 반복 2 리뷰 수정**(99 M5 반복 2 '리뷰 수정'):
  - **늦은 도움** `hp.late`: 싸움 120초부터 용이 받는 피해가 초마다 +4%(최대 ×4). 켜지는 순간 어머니가 "내가 안에서 붙들고 있다. 지금이다, 서리야!" 하고 까닭을 말한다(숨은 도움이 아니다). 잘 피하지만 화력이 약한 판이 용을 24–28% 남기고 13:30 마감에 져 결말을 못 보던 것을 막는다.
  - 체력 68000 → **76000**(빨리 잡는 짝 봇 싸움이 짧아진 몫), 낙하 14 → **18** · 낙뢰 9 → **12**(P2 가 보기보다 안 아팠다).
  - 포효 머리 `entrance.frame_u` x 5.6 → **7.4**(무당이 벌린 입 안에 서 보이던 것).

## 5. 처치 연출 (결과 화면까지 8.0초 — M5 반복 2)

> M5 반복 2: 승천 2.0 → **2.4초**(흰 용이 떠 있는 동안 어머니 말이 시작한다), 어머니 한 줄 1.6 → **2.2초**(굵은 15px · 흰 빛 표 · 따옴표 — 콜드 오픈·판 안의 어머니 말과 같은 모습), 끝 띠 6.6초, 판 마침 `death.total_beats` **8.0**. 승천하는 동안 카메라가 흰 용 머리를 따라 오르고(무당은 최대 96px 밖), HUD 는 처치 0.5초 뒤 걷힌다.


1. HP 0 순간: 히트스톱 0.25초 + 흰 섬광(α 0.3) + 깊은 쿵.
2. 슬로모션 0.3배 1.6초: 꼬리부터 머리까지 몸마디가 차례로 터짐(마디마다 조각 + 금박 + 넋 구슬 분수). 화면 흔들림은 마지막 머리 폭발에서만 1번.
3. 머리 대폭발: 방사형 충격파가 남은 귀신을 전부 날림, 넋 구슬 120개 + 상자 1개 분출 → 0.8초 뒤 전부 무당에게 흡수(연속 레벨업은 결과 정산으로 넘김).
4. 검은 비늘이 타서 떨어지고 **흰 용**이 빛기둥 속에서 승천(2초). 하늘이 새벽빛으로 바뀜.
5. 작은 빛(어머니의 넋)이 내려와 무당 곁에서 사라짐 + 한 줄 "서리야, 잘 보내 주었구나." 
6. 배너 "굿이 끝났다" → 결과 화면(기존 결과·신당 루프).

## 6. 구현 메모 (근거: 분석 지도 boss.md)

- 머리·몸마디는 모두 `EnemyManager` 슬롯(피격·접촉 판정 재사용). 몸마디가 받은 피해는 머리 체력으로 넘긴다(`enemy_bigs.filter_damage`). 머리만 체력바·처치 판정을 가진다.
- 그리기는 전용 렌더러(코드 도형 + 셰이더) 1개가 머리·마디를 순서대로 그림. 마디 위치는 머리 이동 경로 기록(breadcrumb) 기반.
- 예고·탄은 기존 `EnemyHazards`/`ProjectilePool` 경로에 자홍 팔레트로.
- 데이터: `data/enemies.json`에 `boss_heukryong`(+ `boss_heukryong__seg`), 패턴 수치는 `data/boss_heukryong.json`(사람이 고치기 쉽게 분리).
- 봇(`bot_engage`)이 보스를 피하고 공격하도록 패턴 회피 규칙 추가.

## 7. 구현 계약 (M4)

> 2026-12-11 계약 단계(HEAD 4453eeb 기준). M4 구현 묶음 L·M·N·P1·P2와 통합이 이 절을 따른다. 숫자는 `data/boss_heukryong.json`이 기준이다(이 문서와 다르면 데이터가 이긴다). `파일:줄`은 HEAD 기준이다.

### 7.0 지금 있는 장치 (읽은 곳)

- **EM 슬롯**: `handle_of` enemy_manager.gd:866, `slot_of` 870. `spawn` 1240 → `bigs.attach` 1361 → **tier boss면 모두 `boss_spawned`** 1369–1370.
- **종 등록** `_species` 980: tier `""`·`"boss_part"`이면서 id에 `__`가 있으면 minion으로 바뀐다(돌진형, bigs에 안 붙음). `_arch_code` 1184: common·minion이 아니면 `Arc.BIG`. `_sp_cache` 1103: tier boss = 머리 위 바 없음, `F_ELITE_PLUS|F_NO_RECYCLE`.
- **피해**: `_resolve_one` 2333 → `bigs.filter_damage` 2354 → `han -= dmg` → `bigs.after_hit` 2385 → `_kill` 2435(`_kr_record` 2469 = 처치 잔상). `vanish` 1406 = 보상·신호 없음. `kill_now` 3763.
- **그리기**: `_vis_pass` 3475는 `F_HIDDEN`만 건너뛴다. 그림이 없는 종은 자리 표시 그림 + 그림자로 그린다.
- **bigs**: `Ctl` 29, `attach` 165(`arrive` 패턴 신호 206), `think` 287(`_recall` 제외 320), `filter_damage` 1629(페이즈 경계 자름 1666–1678), `after_hit` 1696, `allow_force` 1713, `on_kill` 1728, `bot_engage` 1435. 자리 보스 `_boss_init` 1047은 손님 NPC를 부른다.
- **hazards**: `Shape`·`Act` 27–28, `add_tg` 242, `set_ally` 279, `set_act_bullets` 285, `set_act_zone` 295, `set_act_wave` 305, `cancel_owner` 330(예고만 지우고 장판은 남김), `add_zone` 357, `_fire` 580, `TG_CAP` 160.
- **spawn_director**: 국면 분기 736–794, `_begin_silence` 1832, `_spawn_boss` 1861, `_arena_step` 1885(감속만 있고 당김은 없음), `_resolve_boss` 1903, `_begin_settlement` 1916, `_finish` 2063, 디버그 `--waves-boss-resolve` 166·233.
- **시계**: `Game.advance_tick` game.gd:220. `beat_tick`은 히트스톱·슬로모션 중에도 틱마다 +1이다(결정론, `--speed`를 따른다). `request_slowmo` 263은 한 번에 최대 1.0초. `Juice.hitstop` juice.gd:350은 한 번에 최대 200ms. 가운데 큰 글 자리는 `Juice.claim_center` 498.
- **레벨업 보류**: `run.gd:411 _jeomji_busy`는 PRE_CLEAR·SILENCE·RESOLVED에서 카드를 미룬다.
- **HUD**: `set_boss_bar` hud.gd:551, `clear_boss_bar` 575, `_boss_ratio` 1400. 부르지 않으면 `boss_spawned` 핸들의 han을 읽는다.
- **M3 "상자 귀신 말풍선"**(10:05)은 실제로는 손님 NPC의 공물 말풍선이다(enemy_hazards.gd:1130·1167). 역려 `_boss_init`이 손님을 부르기 때문이다. 용은 손님을 부르지 않으므로 `boss.id`를 바꾸면 사라진다. L이 확인한다.

### 7.1 소유 표

| 묶음 | 고치는 파일(이것만) |
|---|---|
| **L 시뮬** | 새 `enemies/dragon_boss.gd`(+ 선택 `enemies/dragon_patterns.gd`) · `enemies/enemy_bigs.gd`(Kd.DRAGON 훅 + 거구귀 입 피해 데이터화) · `enemies/enemy_hazards.gd`(덧붙이기만) · `data/enemies.json`(용 두 항목 + 거구귀 `mouth_dmg`) · `data/boss_heukryong.json` · `data/waves_stage1.json`의 `boss.*` · `waves/spawn_director.gd`(보스·굿청·해결·정산·마침 함수와 `_load`의 boss 줄만) · `player/player_bot.gd` · **조정①** `enemies/enemy_manager.gd`의 울타리 훅 3곳 · **조정②** `projectiles/projectile_pool.gd`에 함수 1개 덧붙이기 |
| **M 렌더** | 새 `vfx/dragon_renderer.gd`(+ 선택 `shaders/dragon_*.gdshader`) · 새 `tests/dragon_render_preview.gd/.tscn` |
| **N 연출** | 새 `vfx/dragon_cinematics.gd` · `waves/wave_presenter.gd` · `audio/music_director.gd` · `autoload/audio.gd` · `tools/synth_sfx.py` + 새 소리 파일 + `data/audio_*.json` 항목 · `ui/result.gd`(용 결말 줄만) · `vfx/screen_fx.gd` · `vfx/time_of_day.gd` · `vfx/atmosphere.gd` · `vfx/red_moon.gd` · 새 `tests/dragon_cine_preview.gd/.tscn` · **조정③** `audio/sfx_router.gd` |
| **P1 이월** | `ui/hud_timeline.gd` · `ui/hud.gd` · `vfx/dragon_shadow.gd` · `pickups/pickup_manager.gd` · `enemies/enemy_manager.gd`(L 훅 3곳 빼고) · `data/waves_stage1.json`의 `hud.*`·`omens.*` · **조정④** `ui/guide.gd` |
| **P2 성능** | `weapons/**` · `vfx/kill_fx.gd` · `vfx/mass_fx.gd` · `vfx/damage_numbers.gd` · `vfx/vfx_player.gd` · `vfx/power_fx.gd` · `vfx/ring_batch.gd` · `vfx/hit_feedback.gd` |
| **통합** | `tools/*` · `tests/vis_probe.gd` · `autoload/debug_tools.gd` · 문서 · `run/run.gd` 같은 주인 없는 파일 · 각 묶음의 `game/captures/m4_requests_<묶음>.txt` 처리 |

조정한 까닭:

- **① EM 훅 → L**. 코드가 강제한다. 손대지 않으면 (가) 용 부위 19개가 EM 자리 표시 그림과 그림자로 그려진다. (나) 마디도 tier boss라서 `spawn`이 `boss_spawned`를 18번 더 낸다. 그러면 HUD·Save·guide·음악·소리가 마디를 보스로 잡는다. (다) 머리 처치 때 `_kr_record`가 자리 표시 잔상을 그린다. 마디 tier를 `boss_part`로 두는 길은 막혀 있다(→ minion, bigs에 안 붙음). 훅은 `# M4-L dragon` 울타리 안에만 둔다. P1은 `_species`·`spawn`·`_vis_pass`·`_kr_record`와 플래그 상수 줄을 건드리지 않는다. 둘 다 Edit로만 고치고, 파일이 바뀌었다는 오류가 나면 다시 읽고 고친다.
  - H1 플래그 상수 끝(`F_VANISH` 다음): `const F_EXT_DRAW: int = 8388608  # 1<<23 전용 렌더러가 그림(EM은 안 그림·잔상 없음)`. `_vis_pass`는 `F_HIDDEN`과 같이 건너뛰고, `_kill`은 `F_EXT_DRAW`면 `_kr_record`를 부르지 않는다.
  - H2 spawn 1369: `if sp_tier[s] == K.TIER_BOSS and bigs != null and not String(sid0).contains("__"):` → 머리만 `boss_spawned`.
  - H3는 없다. `PRELOAD_SPECIES`에 용을 넣지 않는다(그림이 없음).
- **② projectile_pool → L**. 처치 순간 남은 적 탄을 없애야 한다. `clear_all`은 내 탄까지 지운다. 주인 없는 파일이라 덧붙이기만 한다: `func clear_enemy() -> int`(`F_ENEMY` 탄만 없애고 지운 수를 돌려줌).
- **③ sfx_router → N**. `boss_spawned`에서 `sfx_<종>`을 바로 울린다(sfx_router.gd:169). 용 등장 소리는 N이 등장 단계에 맞춘다. cause `&"dragon"` 처치 소리도 N이 정리한다.
- **④ guide → P1**. `boss_spawned`에 화면 밖 추적 화살표가 붙는다(guide.gd:163). 용 머리 표지는 M이 자홍으로 그리므로, species가 `boss_heukryong`이면 건너뛴다.

### 7.2 시뮬 구조 (L)

- `class_name DragonBoss extends Node`(enemies/dragon_boss.gd). 머리를 attach할 때 **Bigs의 자식 노드 `"Dragon"`**으로 만든다(경로 `Game.enemies` → `Bigs/Dragon`). 머리 detach나 정리 때 `queue_free`. `static func active() -> DragonBoss`(WeakRef, 없으면 null).
- bigs: `Kd.DRAGON`(`boss_heukryong`)·`Kd.DRAGON_SEG`(`boss_heukryong__seg`)를 `_kd_of`에 넣는다. `think`: DRAGON이면 `dragon.tick(dt, pp)`, DRAGON_SEG면 아무것도 안 한다. `_recall` 제외, `allow_force`는 false, `attach`의 `arrive` 패턴 신호도 내지 않는다. `filter_damage`·`after_hit`·`on_kill`은 용 부위면 dragon에 넘긴다.
- 스폰: 머리는 지금처럼 `_spawn_boss`가 `em.spawn(boss.id)`로 만든다. 마디 18개는 dragon이 `em.spawn(seg_id, pos, {"parent": head_h, "no_recycle": true})`로 만든다. 마디 0은 머리 바로 뒤, 17은 꼬리다.
- 부위 플래그: 늘 `F_EXT_DRAW|F_NO_PULLIL`. 등장·전환·처치 중에는 `F_INVULN`. 하늘에 있을 때(등장 1–2단계, 급강하 예고)는 `F_PASS|F_AUTO_TARGET_EXEMPT|F_NONHOSTILE`. 머리 폭발 뒤 머리는 `F_HIDDEN`으로 살려 두고 마침에서 죽인다.
- **체력**: 머리 `han = han_max = hp.base × (1 + scaling.S_salgi.k × 살기)`, `hp.cap`으로 자른다. 마디 han은 1e9(안 죽음). 마디가 맞으면 `filter_damage`는 dmg를 그대로 돌려준다(맞은 반짝임·숫자가 나온다). `after_hit`은 같은 양을 머리 han에서 뺀다. 머리 han은 EM 경로로는 1 아래로 내려가지 않는다(`_kill`을 타지 않게). **han ≤ 1 = "HP 0"** → 처치 연출. 페이즈 경계 0.65·0.30에서 넘치는 피해는 버린다.
- **결정론**: Rng 스트림 `&"dragon"`만 쓴다. `&"ai"`를 건드리지 않으므로 10:00 이전 판은 그대로다. `randf`·`randi` 금지. 시간은 `dt` 누적이나 `Game.game_tick`, 처치 연출만 `Game.beat_tick`.
- **위치**: 19개 부위의 `px/py`는 dragon이 정한다(`em.set_pos`, 속도 0, 질량 inf). 렌더용 이전/지금 위치는 dragon이 틱 끝에 따로 복사한다. `em.ppx`는 루프 순서 때문에 마디에서 틀린다.
- **접촉**: EM 접촉 경로를 쓴다. 부위 `contact` 10, 돌진 중 머리 18, `contact_cd` 0.5.
- **굿청**: 싸움 시작 전에는 `arena_radius()`가 0이다. 시작하면 9u, 전환 2에서 1.5초 동안 7u로 좁아진다. L은 매 틱 `spawn_director.arena_r = dragon.arena_radius()`로 맞추고 `_arena_step`에 안쪽 당김(`arena.pull_speed_u`)을 더한다. r이 0이면 아무것도 하지 않는다.
- **소환**: `boss.adds` 공급 규칙을 쓰고 최소 수만 `summons.min_alive_by_phase`[P1, P2, P3]로 바꾼다. 등장·전환·P2·처치 중에는 멈춘다.
- **음악 큐·형태**: `boss_spawned`의 form은 `&"sal"`로 고정한다(옛 형태 분기 코드가 그대로 돈다). `_spawn_boss`의 `mus_boss_yeokryeo_<form>`은 데이터 `boss.music_cue`가 있으면 그것으로 바꾼다.
- **봇**(player_bot): 예고 안에 있으면 피하고, 그 밖에서는 머리나 가장 가까운 마디를 4~5u 거리에서 돈다. P2에서는 굿청 가운데 쪽을 돈다. 그래야 무작위 봇도 끝낼 수 있다.

### 7.3 패턴 id (`Events.dragon_pattern` · 수치 `boss_heukryong.patterns.*`)

| 페이즈 | id | hazards 기하(자홍, 위협 층 7) |
|---|---|---|
| P1 | `&"dr_charge"` | LINE 예고(Act NONE) → 머리 돌진, 접촉 18 |
| P1 | `&"dr_breath"` | CONE 예고 → **새 Act: 지속 부채꼴** 1.2초, 틱 6×6 |
| P1 | `&"dr_tail_slam"` | CIRCLE ×3, HIT 22 |
| P2 | `&"dr_orb_barrage"` | 여의주 자리 맥동 예고 → **새 고리 탄**(틈·고리마다 회전) |
| P2 | `&"dr_lightning"` | CIRCLE ×5, 자리 고정, HIT 20 |
| P2 | `&"dr_dive"` | LINE(그림자 띠) 1.2초, HIT 24 |
| P2 | (상태) rim 돌기 | 몸 접촉 10. 패턴이 아니고 상태다 |
| P3 | `&"dr_charge_breath"` | 위 둘을 0.9초 예고로 |
| P3 | `&"dr_fire_rain"` | CIRCLE 12 × 3파, HIT 16 |
| P3 | `&"dr_coil"` | 몸 원이 3초 동안 좁아짐 + **틈 표지는 `set_ally` 금색**(05 §3의 "틈 자홍 점멸"을 바꿨다: 자홍 = 피할 것, 04 §2) |
| P1·P3 | `&"dr_summon"` | 기하 없음(신호만, 선택) |

hazards에는 덧붙이기만 한다: 지속 부채꼴 Act, 틈·회전 고리 탄(`set_act_bullets` 옆에 새 함수), `clear_owner_zones(handle)`(장판은 `cancel_owner`가 지우지 않는다). 기존 함수의 서명과 동작은 바꾸지 않는다. **피해 0인 것(밀어내기 파동 등)은 hazards에 넣지 않는다**(자홍으로 그려지므로).

### 7.4 읽기 전용 API (M·N이 읽음)

M·N은 `DragonBoss` 타입 이름을 쓰지 않는다. 병렬 작업 중 L 파일이 없으면 파싱이 깨지기 때문이다. 다음처럼 찾고, `d.call(&"head_pos") as Vector2`처럼 읽는다. 모든 함수는 값만 돌려주고 새로 할당하지 않는다. Packed 배열은 내부 버퍼를 그대로 주므로 고치지 않는다. 그리는 위치는 `prev.lerp(cur, Game.render_alpha)`.

```gdscript
func _dragon() -> Node:
	var em: Node = Game.enemies
	return em.get_node_or_null(^"Bigs/Dragon") if em != null else null
```

| 함수 | 돌려줌 |
|---|---|
| `const SEG_N: int = 18` | 마디 수 |
| `phase() -> int` | 0 등장 · 1·2·3 · 9 처치 연출 · 10 사라짐 |
| `entrance_stage() -> int` · `entrance_t() -> float` | 1..4 · 단계 안 진행 0..1 |
| `in_transition() -> bool` · `transition_t() -> float` · `transition_to() -> int` | 전환 무적 중 · 0..1 · 2·3 |
| `head_pos()` · `head_prev() -> Vector2` | 월드 px(판정 중심) |
| `head_dir() -> Vector2` | 단위 벡터 |
| `head_height() -> float` | 0 땅 .. 1 하늘(그림 y 올림·그림자 크기) |
| `seg_pos()` · `seg_prev() -> PackedVector2Array` | 18개 |
| `seg_radius() -> PackedFloat32Array` | 그림 반지름 px 18개(28 → 10) |
| `flash_ticks() -> PackedInt32Array` | 19개. [0] 머리, [1+k] 마디 k의 마지막 피격 `game_tick`(`em.flash_tick` 복사), 2틱 흰 반짝임용 |
| `seg_popped() -> PackedByteArray` | 1 = 처치 연출에서 터짐(그리지 않음) |
| `is_sky()` · `is_burning()` · `is_cracked() -> bool` | P2 하늘 · P3 불 · 전환 2 시작부터 균열 |
| `mouth_open() -> float` | 0..1(숨결 예고·포효) |
| `yeouiju_pos() -> Vector2` · `yeouiju_charge() -> float` | 없으면 `Vector2.INF` · 압박 0..1 |
| `pattern(slot := 0) -> StringName` · `pattern_tele_left(slot := 0) -> float` · `pattern_aim(slot := 0)` · `pattern_dir(slot := 0) -> Vector2` | 활성 패턴 2칸(없으면 `&""`) |
| `arena_center() -> Vector2` · `arena_radius() -> float` | px, 좁아짐 반영, 싸움 전 0 |
| `hp_ratio() -> float` · `phase_ticks() -> PackedFloat32Array` · `pressure() -> float` | 0..1 · [0.65, 0.30] · 0..0.32 |
| `death_t() -> float` · `death_pos() -> Vector2` | HP 0부터 박 시계 초(아니면 -1) · 머리 자리 |
| `head_slot()` · `head_handle() -> int` | EM 슬롯·핸들 |
| 쓰기(L·spawn_director·디버그만) | `finish_kill()` · `debug_kill()` |

### 7.5 신호 (`game/autoload/events.gd` 끝, 이미 넣음)

| 신호 | 보냄 · 시각 | 받음 |
|---|---|---|
| `dragon_entrance(stage: int, params: Dictionary)` | L. 10:02 단계 1(그림자) → +1.0 2(내려옴) → +2.2 3(포효+이름, `push_commons`) → +3.0 4(싸움 시작) | N 연출·음악·소리, M |
| `dragon_phase_changed(phase: int, hp_ratio: float)` | L. 1 = 싸움 시작, 2·3 = 전환 시작, 9 = HP 0 | N: `Audio.music.boss_phase(n)`(music_director.gd:778), 하늘·불길. M |
| `dragon_pattern(pattern: StringName, telegraph_s: float, params: Dictionary)` | L. 예고 시작 틱. 용은 `enemy_pattern`을 내지 않는다 | N 소리·몸짓, M 입·움찔 |
| `dragon_hurt(pos: Vector2, damage: float, seg: int)` | L. 0.25초에 최대 1번 | N 소리 |
| `dragon_died(pos: Vector2)` | L. HP 0 틱 1번 | N(연출 시작), spawn_director(L), M |
| `dragon_death_step(step: StringName, index: int, pos: Vector2)` | L. `&"seg"` 17→0, `&"head"` -1 | N(조각·금박·구슬 분수·흔들림), M |
| `dragon_sequence_done()` | **N**. 배너가 다 보인 뒤 1번 | spawn_director(L) |
| `dragon_left(reason: StringName)` | L. `&"timeout"`·`&"debug"` | N·M 정리 |

### 7.6 처치 → 마침 흐름 (시각 = HP 0부터 박 시계 초, `boss_heukryong.death.*`)

| t | L(시뮬) | N(연출) | M(렌더) | spawn_director(L) |
|---|---|---|---|---|
| 0 | `dragon_phase_changed(9)` → `dragon_died`. `hazards.cancel_owner(머리)` + `clear_owner_zones(머리)` + `projectiles.clear_enemy()`. 살아 있는 잡귀 모두 `F_NONHOSTILE`. 부위 `F_INVULN|F_PASS|F_AUTO_TARGET_EXEMPT`. `Juice.hitstop(250, 3)`(200으로 잘림). `Game.request_slowmo(0.3, 1.0, 3)` | 흰 섬광 α0.3(`Juice.flash`), 깊은 쿵 | 머리 멈춤, 균열 최대 | `phase = RESOLVED`(레벨업 카드 보류), `_dragon_end = true`로 정산 분기를 건너뜀, adds 멈춤, `_release_arena()`. **`boss_resolved`는 아직 내지 않는다** |
| 0.85 | `request_slowmo(0.3, 1.0, 3)` 한 번 더(합 약 1.85초) | | | |
| 0.25–1.85 | 마디 17→0 차례로 `dragon_death_step(&"seg", k)` + `em.vanish(마디)` | 마디마다 조각·금박·구슬 분수(그림만) | 터진 마디는 안 그림 | |
| 1.85 | `dragon_death_step(&"head", -1)`, 남은 잡귀 `em.vanish`(보상 없음), 머리 `F_HIDDEN` | 충격파(흰·먹·금, **자홍 금지**) + 흔들림 1번(`Juice.allow_boss_shake`) + 구슬 120 + 상자 1(그림만) → 0.8초 뒤 무당에게 빨려듦 | 머리 안 그림 | |
| 2.65–4.65 | | 빛기둥 + 새벽빛(후처리 층 5, time_of_day·screen_fx) | **흰 용 승천**(몸 그리기를 흰 팔레트로) | |
| 4.4–5.7 | | 어머니의 작은 빛 + 한 줄 "서리야, 잘 보내 주었구나." | | |
| 5.7–6.6 | | 배너 "굿이 끝났다"(`Juice.claim_center`) → 끝나면 `Events.dragon_sequence_done` | | |
| 완료 또는 10.0 | | | | 시뮬 틱에서: `boss_kind = haewon` → `dragon.finish_kill()`(`em.kill_now(머리, haewon, &"dragon")`) → `_resolve_boss()` → `boss.dragon.skip_settlement`이면 `route = &"dragon_ascend"` → `_finish(true)` → 결과 화면 |

- 구슬 120·상자 1은 **그림만**이다. 경험치나 상자 화면은 없다(판이 곧 끝나고, 05 §5의 "연속 레벨업은 결과로"를 이것으로 만족한다). 머리 처치는 `kill_now` 한 번뿐이므로 Save는 `boss_haewon` 1을 센다(save.gd:814, 넋 보상 유지). 마디는 **절대 kill하지 않고 `vanish`만** 한다(`enemy_killed` 18번 방지).
- cause `&"dragon"` 처치에는 아무 반응도 하지 않는다: P2의 hit_feedback.gd:622 `boss_result` 피드백·kill_fx·mass_fx, P1의 pickup_manager.gd:604 보스 상자 2개, N의 sfx_router 처치 소리. 처치 연출이 대신한다.
- HP 0 틱에 무당도 죽었다면 지금 규칙대로 패배가 이긴다. 처치 연출 중에는 피해원이 없다(예고·장판·적 탄 제거, 잡귀 비적대, 공급 정지).
- **시간 초과**: 용이 살아 있는데 `forced_saja_sec`(810)이 되면 지금처럼 `_begin_settlement(&"timeout")` → `_vanish(머리)`가 된다. dragon은 머리 detach를 보고 마디 vanish·예고·장판을 지우고 `dragon_left(&"timeout")`을 낸 뒤 사라진다. 그다음은 기존 사자 정산이다.
- **디버그**: `--waves-boss-resolve=haewon|toechi`는 용이면 `dragon.debug_kill()`(머리 HP 0 → 위 흐름 전체)로 간다. 용은 늘 해원이다.
- **HUD**: 손댈 것이 없다. 기본 경로가 머리 han을 읽고, 눈금은 `hud.boss_phase_ticks`가 정한다. N은 처치 1.0초 뒤 `Game.run_root.get("hud").clear_boss_bar()`를 부른다. P1은 `set_boss_bar`·`clear_boss_bar` 서명을 바꾸지 않는다. 바 변신을 `dragon_entrance(4)`까지 미루는 것은 P1 선택이다.

### 7.7 그리기 층 규칙

- **몸(먹 비늘)**: 월드 z 2. 잡귀(0..2) 위 끝, 내 공격(5..6) 아래. 꼬리에서 머리 순서로 그리고 머리를 마지막에. y 정렬은 하지 않는다.
- **자홍 부분**(갈기·눈·균열·입 안·여의주): M의 CanvasLayer 7 노드, `ThreatLayer.make_layer(host, K.THREAT_LAYER, "DragonThreat", true)`(무당 몸 구멍).
- **화면 밖 머리 표지**: CanvasLayer 6, 화면 가장자리에 자홍 화살표 + 작은 머리(M).
- **판정 기하**(예고·숨결·낙뢰·불비·돌진 선·급강하 띠): 모두 hazards(L), 위협 층 7. M·N은 위협 기하를 따로 그리지 않는다.
- **피해 없는 것**(포효 밀어내기, 머리 폭발 충격파, 승천 빛): N이 흰·먹·금으로 그린다. 층 5 이하나 월드 z ≤ 6. 장식 불(P3 금줄 불길, 불타는 몸 불꽃)은 주황 `#ff8a3a` 계열이고 자홍은 쓰지 않는다(04).
- **하늘·어둠·새벽**: 후처리 층 5(N). 위협 층 7은 색보정을 받지 않는다(이미 그렇다).
- **가운데 큰 글**은 한 번에 하나다(04 금지): 이름 "흑룡", 어머니 한 줄, "굿이 끝났다". 용일 때는 wave_presenter의 `boss` 형태 배너와 `boss_resolved` 배너를 끈다(N). 금줄은 싸움 시작부터 그리고 반지름은 `director.arena_r`, 불탈 때는 주황 불길(N).
- **흔들림·히트스톱**: 히트스톱은 처치 0초에 1번(L, 시뮬 경로). 흔들림은 머리 폭발 1번과 포효(등장·전환) 약하게(N).

### 7.8 성능 예산

| 부분 | 예산 | 재는 곳 |
|---|---|---|
| 시뮬(dragon tick + 부위 19 + 패턴) | ≤ 0.4ms/틱 | L, `Time.get_ticks_usec` 합 |
| 렌더(dragon_renderer) | ≤ 0.6ms/프레임 | M |
| 연출(dragon_cinematics) | ≤ 0.3ms/프레임, 처치 연출 6.6초 동안만 ≤ 1.5ms | N |

틱·프레임마다 새 Array·Dictionary를 만들지 않는다(신호 params는 드물어서 괜찮다). hazards 예고는 한 번에 40개 이하(`TG_CAP` 160의 1/4).

### 7.9 로그 (`--autotest`일 때만 print, 시각 = `K.fmt_time(Game.time_sec())`)

```
[dragon] 10:02 spawn h=<핸들> hp=<정수> segs=18
[dragon] 10:02 entrance stage=<1..4>
[dragon] 10:05 phase=1 hp=<현재>/<최대> (100%)
[dragon] mm:ss pattern <id> tele=<초> aim=(<x>,<y>)u d=<무당 거리 u>
[dragon] mm:ss phase=<2|3> hp=<현재>/<최대> (<%>) t_phase=<직전 페이즈 초>
[dragon] mm:ss status phase=<n> hp=<%> pressure=<0..0.32> adds=<살아 있는 잡귀> d=<u>     (15초마다)
[dragon] mm:ss died fight=<초> p1=<초> p2=<초> p3=<초> hits=<무당이 맞은 수> dmg=<무당이 받은 합>
[dragon] mm:ss death step=<seg k|head> bt=<박 초>
[dragon] mm:ss sequence done bt=<박 초> by=<cine|timeout>
[dragon] mm:ss left reason=<timeout|debug>
[dragon] perf sim=<평균ms>/<최대ms>          (L, 2분마다)
[dragon] perf render=<평균ms>/<최대ms>       (M)
[dragon] perf cine=<평균ms>/<최대ms>         (N)
```

기존 `[waves] … boss resolved …`·`stage_finished` 줄은 그대로 둔다.

### 7.10 데이터

- 만든 것: `data/boss_heukryong.json`(hp·phases·entrance·arena·body·pressure·pacing·summons·patterns·death). `data/enemies.json`의 `bosses` **끝에** `boss_heukryong`·`boss_heukryong__seg`(tier `"boss"`를 박아 둠). `bosses.0`은 역려 그대로다(enemy_bigs가 `bosses.0.form_sal.*`로 읽는다).
- 체력 임시값 66000: M3 봇 pair 시드 1이 자리 보스(살형 48000)를 103.4초에 풀었다 → DPS 약 490 × 140초 ≈ 68600. 통합이 봇 3회 실측으로 맞춘다.
- `waves_stage1.boss.id`는 아직 `boss_yeokryeo`다. L은 용이 끝까지 돌 때 `"boss_heukryong"`으로 바꾸고 새 키를 더한다: `boss.dragon {skip_settlement: true, route: "dragon_ascend"}`, (선택) `boss.music_cue`. `--boss-id=<id>` 디버그 인자(`DebugTools.arg`)로 옛 보스를 고를 수 있게 한다.
- 거구귀 입 피해: `elites[elite_geogu_gwi].patterns[geogu_inhale].mouth_dmg`를 9 → **15**로 바꾼다(지금 코드 동작 그대로, changelog M3 항목 6). enemy_bigs.gd:508이 이 값을 읽는다(기본 15).

### 7.11 다른 묶음에 대한 요청

- **P2**: hit_feedback.gd:622는 cause `&"dragon"`이면 건너뛴다. kill_fx·mass_fx도 같다.
- **P1**: pickup_manager.gd:604는 cause `&"dragon"`이면 상자를 내지 않는다. guide.gd:163은 `boss_heukryong`이면 추적하지 않는다.
- **N**: result.gd 결말 `"dragon_ascend"`의 제목은 "굿이 끝났다", 한 줄은 N이 쓴다. sfx_router.gd:169는 용이면 등장 단계 소리로 바꾼다.
- **통합**: `godot_check.sh --geodum`은 정산이 있는 보스에 기대므로 `--boss-id=boss_yeokryeo`를 붙인다. `--full`은 용 처치(`run_finished victory=true`, ending `dragon_ascend`)와 시간 초과를 둘 다 통과로 본다. vis_probe에는 용 장면(등장·P1·P2·P3·처치)을 넣는다.

### 7.12 구현 현황 (M4 반복 1·2 통합, 2026-12-11)

> L·M·N·P1·P2 묶음(반복 1)과 A·B·C·D 묶음(반복 2), 통합이 끝난 작업 트리 기준. 설계(§1–§6)나 계약(§7.0–§7.11)과 **다르게 만든 곳**과 그 까닭만 적는다. 같은 곳은 적지 않는다. 계약 바뀜의 원문은 `game/captures/m4_contract_changes.txt`(L-1..L-6, N-1..N-4). 반복 2 가 바꾼 반복 1 줄은 "**반복 2:**" 로 지금 값을 덧붙였고, 반복 2 에서 새로 생긴 곳은 표 끝 "(반복 2)" 줄이다(결정 99 M4-21..99, 원문 `game/captures/m4b_decisions_*.txt`).

| 곳 | 설계·계약 | 지금 빌드 | 까닭 |
|---|---|---|---|
| §4 체력 | 임시 66000 | `hp.base` **61000**(× 살기 배율 → 실제 67–72k) | 봇 pair 시드 1–3 실측 DPS 435–615. 61000 에서 싸움 132.8 / 112.7 / 155.9초(평균 133.8, 목표 2:00–2:30 안). 시드 차이 ±15%. **반복 2:** `hp.base` **46000** — 이어치기·잡귀를 늘려 봇 DPS 가 줄었고 무작위 봇 시드 1·3 이 13:30 전에 15초 넘게 남기도록(실측 52·76초). 짝 싸움 124.6 / 103.7 / 107.2초(평균 1:51.8). 데이터 `target_fight_sec` [120,150] 은 옛 값 그대로(봇 기준은 1:45–2:15) |
| §7.10 거구귀 입 피해 | 데이터 9 → 15(코드 그대로) | 데이터·코드 기본값 **12** | L 작업 지시가 12 로 정했다(L-1). 10:00 전 판이 M3 와 조금 다르다(봇 레벨 곡선은 M3 ±1 안) |
| §3·§7.3 똬리 조이기 | 몸 원 3초 좁힘 + 틈 금 표지 | 앞에 1.0초 자홍 띠 예고(몸이 고리 자리로 모이는 동안 접촉 없음) + 3초 좁힘 + 끝에 안쪽 원 1.0초 예고 짓누름(14) | 예고 없이 몸이 무당 위로 미끄러져 오지 않게, 가운데에 서 있는 것이 틈으로 나가는 것보다 안전하지 않게(L-2) |
| §7.6 처치 0초 | 머리 주인 예고·장판만 지움 | 모든 주인의 위협 예고·장판·지속 부채꼴(`cancel_all_threats`) + 적 탄 + 1.85초 남은 잡귀 vanish | "처치 연출 중 피해원 없음"을 잡귀 예고까지 지키려고(L-3) |
| §7.7 가운데 큰 글 | 등장 3단계 이름만 | 등장 1단계(10:02)부터 이름이 끝날 때까지 가운데 자리를 잡는다 | 등장 중 위쪽에 다른 큰 글이 끼지 않게(N-1) |
| §7.6 빛기둥·번개 | 후처리 층 5 | 새벽빛만 층 5. 빛기둥은 월드 z 3(흰 용 아래), 번개 줄기는 월드 z 6 | 층 4 에 그린 번개가 후처리 화면 복사에 안 잡혀 보이지 않았다(N-2) |
| 보스 음악 | 등장 끝(10:05)에 큐 | 등장 3단계 포효(10:04.2)에 장단 시작, 처치(페이즈 9)에 거둠 | 포효가 첫 박(N-3). `waves_stage1.boss.music_cue` 는 비워 둠 — 옛 큐 `mus_boss_yeokryeo_sal` 이 그대로 와서 장단은 `jd_eotmori`. **반복 2:** `audio_jangdan boss_music.dragon_*` 흐름 — 정적 중 −79dB 로 미리 틀어 두고(등장 2단계까지 못 했으면 그때 당김) 포효에 음량만 올림 → P1·P2 엇모리 / P3 휘모리(0.5초 교차) + 페이즈별 층 음량 → 처치 0.12초에 끊고 침묵 → 2.65박 새벽 진양조(D-8, M4-97) |
| §7.6 HUD | 손댈 것 없음(바 변신 미루기는 선택) | 흑룡이면 보스 바·할 일 줄("흑룡을 쓰러뜨리세요")을 `dragon_entrance(4)`(10:05)와 이름 글 끝(3단계 + `cine.name_sec`) 중 늦은 때까지 미루고, 용이 한 번 내려온 뒤에는 "용이 내려오기까지" 진행 바를 다시 그리지 않으며, `dragon_died` 뒤에는 목표 줄을 비운다(체력 30% 아래 "위험! 무리에서 빠져나가세요" 포함) | 등장·처치 연출 중 위쪽 3분의 1에는 이름 / 어머니 한 줄 / "굿이 끝났다" 하나만(통합, N 요청 6 · m4_it1 캡처 10:05·12:07) |
| §7.6 처치 연출 카메라 | 없음 | 렌더 전용 끌림: 0.15→0.65초에 죽은 머리 쪽으로(차이 × 0.6, 가로 ±5.5u · 세로 ±2.6u), `mother_at` 앞 0.5초부터 0.7초에 걸쳐 무당에게 돌아옴(`GameCamera.focus_*`, N 이 구동) | m4_it1(시드 2)에서 머리가 무당 오른쪽 8u 밖에서 죽어 마디 터짐·머리 폭발·흰 용이 화면 밖이었다. 무당은 늘 화면 안. 시뮬은 카메라를 읽지 않는다. **반복 2:** 고정 상한 대신 처치 틀(D-1) — 처치 박 0 부터 무당·죽은 머리(`death_focus()`)·지금 터지는 마디(`death_pop_pos()`)를 축마다 가장자리 60px 안에, 다 안 들면 무당 여백을 40px 까지 줄임, 끌림 중 룩어헤드 거둠, 어머니 한 줄 전 0.7박 동안 무당으로 돌아옴. 줌 아웃 없음 |
| §5 연출 글 | 코드 기본값 | `boss_heukryong.json` `cine.*`(이름 밑글·이름 유지 1.7초·경고 안내·싸움 띠·끝 띠 밑글) | 데이터로 고칠 수 있게(N-4 → 통합이 넣음) |
| §1 P2 하늘 모습 | — | 하늘에 있는 동안 몸을 판정보다 약 13px(급강하 예고 때 최대 30px) 위에 그리고, 판정 자리는 바닥 그림자로 보인다 | "날아 있다"로 읽히게(M). 사람 시험에서 조준이 어긋나 보이지 않는지 확인 필요 |
| §7.11 처치 반응 | P2 가 hit_feedback 에서 cause `&"dragon"` 건너뜀 | 통합이 넣음(hit_feedback 이 처치 파편·글자·`boss_result` 를 내지 않음 → kill_fx·mass_fx 도 안 탐) | P2 묶음이 이 파일을 고치지 않았다 |
| 결과 화면 | 결말 한 줄만(N) | 흑룡 판이면 시간 초과 줄 "흑룡을 다 풀지 못했다…", 비율 줄은 "풀어 줌 N%"(역려 얼굴 없음), 진행 막대 마지막 이름표 "흑룡", 시각은 "/ 20:00" 분모 없이 | 흑룡 판에 옛 보스 이름·20분 판 분모가 나왔다(통합, N 요청 3). 막대 눈금(20:00 기준 시험·큰 귀신 자리)과 나머지는 M5. **반복 2:** 막대 = 0:00 ─ HUD 사건 표지 ─ 10:00 · 흑룡 싸움 구간 24% · 끝 용 머리 표지(처치 = 금빛 + 흰 용 ✓), 요약 한 줄 "풀어 줌 · 레벨 · 흑룡과 싸움 m:ss", 한 열 환산 표, 처치면 새벽빛 띠 + 작은 흰 용(C-1..C-5, 싸움 기록은 HUD 메모리 `HudTL.fight` — 세이브 키 없음) |
| 손님 말풍선 | 용은 손님을 부르지 않음 | 그대로 + 안전망: `boss.pre_clear_sec`(9:45) 뒤에는 손님 공물 말풍선을 새로 띄우지 않는다 | P1 요청 2 |
| 무작위 봇 | "무작위 봇도 끝낼 수 있다"(§7.2) | 3판 중 1판만 처치(181.5초), 2판은 13:30 시간 초과(용 체력 5%·13% 남음) | 무작위 점지 빌드 DPS 가 pair 의 약 2/3. 체력을 낮추면 pair 가 2:00 아래로 내려간다 — 결정 필요(99 M4-9). **반복 2:** 3판 모두 처치(12:38 · 12:29 · 12:14, 13:30 까지 52 · 61 · 76초 남음), 싸움 154.0 / 144.9 / 129.8초. 시드 3 은 싸움 중 부활 1 |
| §5 처치 연출 길이 | 약 6초(배너 5.7–6.6) | 약 7.4초 박 시계(어머니 한 줄 4.4–6.0, "굿이 끝났다" 6.0–7.4) | 리뷰 수정 F-1: 끝 띠 밑글·어머니 한 줄이 다 보이는 때가 0.4–0.5초뿐이라 읽히지 않았다(m4_it1 11:59). **반복 2:** 판 마침은 연출 신호가 아니라 박 시계 `death.total_beats` 7.4(시뮬, B-3) — `dragon_sequence_done` 은 로그만(실측 7.15–7.28 박, 늘 마침보다 앞). 흰 섬광 α 0.45 · 실시간 0.26초 유지(데이터 `flash_alpha` 0.3 보다 큼, D-3) |
| §2 등장 자리 | 화면 위로 그림자 → 내려옴(자리 정함 없음) | 소용돌이 가운데 = 무당 + (스폰 쪽 ±5.0u, 아래 1.2u), 포효 = 그 원의 148°(왼쪽 32°) → 머리가 무당 옆 아래 약 (2.8u, 2.6u)에서 포효 | 리뷰 수정 F-2: 스폰 자리(무당 앞 8u)는 화면 위 가장자리라 머리가 시계 뒤, 몸이 가운데 이름 띠 밑에 걸렸다(m4_it1 10:04·10:05). `entrance.frame_u`·`roar_end_deg` |
| §2 전환 1 | 1.5초 무적 + 하늘로 솟구침 | 전환 1.5초 동안 + 테두리에 닿을 때까지(최대 4초) 하늘: 접촉·조준·피해 없음, 테두리로 2배 빠르게. 렌더 전용 카메라 끌림(세기 0.6)으로 솟구치는 장면을 화면 안에 | 리뷰 수정 F-3: 무당 곁에서 전환되면 테두리로 가는 머리·몸이 무당을 5초에 8번 쳤다(시드 2) · 하늘 페이즈 시작이 화면 밖이었다(m4_it1 10:41). `rim_circle.fly_speed_k`·`fly_max_sec` |
| §3 불비 | 무작위 원 12개 × 3파 | 무작위 그대로, 한 파 안 원 가운데끼리 2.6u 이상 · 무당보다 2.8u 넘게 위에는 안 둠 | 리뷰 수정 F-4: 원이 한 덩어리로 겹치고 위쪽 시계·보스 바 밑에 깔렸다(m4_it1 11:33). **반복 2:** 한 파 **8개** × 3파, 앞 파(아직 보이는) 원과 1.6u 이상(`wave_gap_u`, 파마다 무당 자리 원은 제외), 자리 24번 뽑기, 못 놓으면 건너뜀. 불비 예고 채움 α 를 낮춤(B-8) |
| §3 돌진·급강하 판정 | 띠 = 머리 너비 | 돌진은 머리 접촉 원 앞끝이 띠 끝에서 멈춤(거리 − 머리 반지름), 급강하 머리는 띠 끝에서 머리 반지름 안쪽에 내려앉고 띠 폭 2.4 → 2.6u | 리뷰 수정 F-5: 띠 끝 너머 1.3u(급강하는 옆 3px 도)가 예고 없이 맞았다 |
| §4·§7.3 패턴 사이 쉼 (반복 2) | 페이즈마다 쉼 2.2 · 1.8 · 1.4초 | **1.38 · 1.15 · 0.9초**, P3 는 시각과 무관하게 최소 압박 `pressure.p3_min_cut` 0.21. 예고 0.8–1.2초 · 동시 2 는 그대로 | 07 심사 "봇 pair 피해 24–34, 위협이 안 느껴짐". 즉사·짧은 예고 대신 밀도로(B-5) |
| §3 이어치기 (반복 2) | 패턴은 하나씩 | `pacing.combos`: 머리 패턴 뒤 머리 아닌 패턴을 확률로 곧바로(앞 예고가 때리는 순간 + 지연) — 돌진→꼬리 0.7 · 숨결→꼬리 0.45 · 내리꽂기→낙뢰 0.7 · 여의주 탄막→낙뢰 0.55 · 돌진숨결→불비 0.6. 한 번만(사슬 없음), 똬리 뒤 없음, 머리 패턴 둘 동시 금지 | 같은 이유(B-4). 봇 판마다 9–22번 |
| §3 한 번 맞으면 거둠 (반복 2) | 각 원은 제 예고대로 판정 | `pacing.one_hit` = 꼬리 · 낙뢰 · 불비: 그 패턴이 무당을 한 번 맞히면, 무적(0.4초) 뒤에 터질 남은 원을 0.2초에 거두고 그 패턴을 끝냄. 거둔 원의 소리(D-10)·낙뢰 번쩍임(M4-95)도 안 냄 | 봇 부활 3/16판이 모두 무적보다 짧은 간격의 몰아 맞기였다 — 05 §4 "쉬운 방향"(B-15) |
| §3 꼬리 내리찍기 (반복 2) | P1 | **P1 · P3** | P3 바닥 원 패턴이 불비뿐이라 봇 P3 피해 0 · 13 · 0(B-16) |
| §2 잡귀 소환 (반복 2) | P1 · P3 잡귀, P2 는 탄막 | 동시 최소/상한 P1 22/26 · **P2 6/8(새)** · P3 28/32, 화면 가장자리 고리에서 | P2 가 탄막만이라 원 궤도로 쉽게 피했다 — 무리 사이로 길을 고르게(B-6) |
| §4 보스전 성장 (반복 2) | 처치 구슬은 그림만(M4-11) | 전환 T1(65%)·T2(30%) 시작에 머리 둘레에 비늘 구슬 24개(합 = 그때 레벨 필요 경험치 × 1.0, 자리 Rng `dragon`), 전환이 끝나는 틱에 무당에게 끌려옴. 전환 동안·등장 중 점지 카드는 미룸 | 07 심사 "보스전 2분 동안 레벨 25 에 멈춤"(G4). 짝 봇 싸움 중 레벨 23 → 26(B-7) |
| §7.2 결정론 (반복 2) | 시뮬 60Hz · Rng 스트림 | + 봇 입력을 틱 안에서, 레벨업 사건·카드 여는 틱을 틱 단위로(`levelup.ready_to_open()`, 안전망 박 틱 90), 판 마침 = 박 시계 | 같은 시드도 배속·창/헤드리스·캡처 일정에 따라 갈렸다(반복 1 m4_it1_p3). 지금은 헤드리스 ×10 과 창 캡처의 `[waves]`·`[growth]`·`[dragon]` 246줄이 같다(B-1..3, M4-82) |
| §1 모습 (반복 2) | 코드 도형 머리 + 자홍 갈기·눈 | 3/4 옆모습 머리(사슴뿔 · 들린 코 · 벌린 입 · 수염 · 먹 갈기), 그림만 약 1.3배(판정 그대로), 자홍은 눈·목 갈기 안쪽·외곽 1px·여의주·P3 균열·숨결 입 빛만(용 픽셀 중 0.7–5.8%), 등 가시 → 먹 불꽃, 다리 4 몸 밖 | 640×360 에서 "자홍 가시 달린 검은 덩어리 · 톱날 띠"였다(A-1..5). 외부 스프라이트는 아직(08) |
| §7.7 그리기 층 (반복 2) | 처치 팡·흰 용 = 월드 층 | 처치 팡 CanvasLayer 6 `DragonPop`, 흰 용 CanvasLayer 6 `DragonWhite`(후처리 위, 무당 구멍 `dragon_hole.gdshader`) | 월드 층은 시간대·새벽 색보정에 눌려 옅은 거품·분홍 벌레로 보였다(A-7·A-8·A-10) |
| §5 빛기둥 (반복 2) | 빛기둥 | 가로 자리 = 렌더러 `white_origin()`, 바깥 띠 84px | 빛기둥과 흰 용이 다른 자리였고, S 자로 흔들리는 흰 용이 기둥 밖으로 나갔다(D-4, M4-87) |
| §2 포효 틀 (반복 2) | 카메라 손대지 않음 | 3단계부터 4단계 + 0.3초까지 렌더 끌림: 얼굴을 가장자리 가로 70 · 세로 46px 안, 무당 머리 꼭대기는 이름 띠 아래 | 포효 얼굴이 화면 왼쪽 아래에서 잘렸다(D-6). 캡처에서 코끝·이빨이 이름 띠 흐린 끝에 닿는다. **M5:** 얼굴 가운데 규칙(위 128px 등) 대신 **머리 전체 상자**(뿔 끝·갈기·코·벌린 턱 표본 20점)를 무기 칸·아이템 줄·시계에서 40px(+10) 넘게, 이름 카드에서 24px 넘게, Lv 칸 밖에 두는 자리를 고른다(Q D-Q6). 무기 칸·시계 자리는 `hud.top_left_rect()`·`clock_rect()`, 머리 변환은 렌더러 `head_xform()`·`head_scale()`·`head_k()` 에서 읽는다(통합 R-Q1·R-Q2). 수치는 1배속 640×360 에서만 뜻이 있다 |
| §7.6 HUD 위험 줄 (반복 2) | — | 흑룡이 내려온 뒤 체력 위험 줄 "위험! 자홍빛 밖으로 비켜서세요" / 20초 넘게 "용 몸에서 떨어져 자홍빛을 피하세요" | '무리에서 빠져나가세요'는 용 싸움에 틀린 지시(C-10) |
| §7.8 성능 (반복 2) | 시뮬 ≤ 0.3 · 그리기 ≤ 0.6 · 연출 ≤ 1.5ms | 창 1920×1080 실측: 시뮬 평균 0.02–0.05 · 판 최대 0.48ms, 그리기 평균 0.24–0.36 · 최대 0.66ms, 연출 처치 중 평균 0.19 · 최대 1.41ms | 반복 1 창 실행의 포효 틱 15ms 는 보스 장단 시작이 포효 틱 처리기 안에서 돈 것이었다 — 미리 틀기를 당기고 못 했으면 call_deferred(M4-97) |
| §4 체력·밀고 당기기 (M5) | 고정 쉼 · `hp.base` 46000 | `hp.base` 48000, `pacing.rubber`(≥70% 쉼 ×0.7 · 이어치기 ×1.3 / <40% 쉼 ×1.8 · 이어치기 없음), 꼬리 18 · 낙뢰 16 · 여의주 고리 4 · P3 경계 0.35 | 불비가 다른 예고를 피하게 된 뒤 잘 피하는 짝 봇 피해 21–29, 몰린 판은 164 · 부활. 한 밀도로 양 끝을 못 맞춤(Q D-Q2·D-Q4) |
| §7.2 몸 접촉 (M5) | 마디마다 접촉 쿨다운 0.5초 | 한 번 맞으면 몸 전체 1초 비적대(`body.contact_grace_sec`, 시뮬 틱 안 → 결정론) | P3 머리+몸 지나감이 2.2초에 50 을 쌓았다(Q D-Q3) |
| §3·§4 피해·쉼·체력 (M5 반복 2) | 무거운 한 방 · 긴 쉼 | 가벼운 한 방 · 자주 · 앞길 막기, `hp.base` 68000, `presence`·`openers`·조이는 P2 벽 · 낮은 정기에서 피해 줄임(§4 M5 반복 2 줄) | 심사 "첫 두 페이즈가 길고 안전한 때리기"(D 5–14) |
| §1 피부 (M5 반복 2) | 세 페이즈가 같은 먹빛 | 1 먹 · 2 하늘(달빛 테) · 3 불(숯 + 주황 안쪽 불빛), 자홍 테는 몸 바깥 1px | 페이즈가 바뀐 줄 모르겠다는 심사(V-h) |
| §2 이름 띠 (M5 반복 2) | 먹 0.86, 세로 80 | 먹 0.97, 세로 90(y 62–152), 싸움 머리가 닿으면 0.2초에 거둠, 등장 동안 피해 숫자 숨김 | 이름 글 뒤로 귀신·무늬가 비쳤다(H 7) |
| §5 처치 (M5 반복 2) | 7.4초, 카메라 고정, 어머니 글 작은 글씨 1.6초 | 8.0초, 카메라가 흰 용 머리를 따라감, 어머니 글 굵게 2.2초 | 이 판의 절정인 흰 용 얼굴이 잘리고 마지막 말을 읽다 말았다(H 8, 통합) |
| §2 첫 만남 (M5) | 10:00 등장이 첫 만남 | 첫 실전 앞 콜드 오픈(7.2초, 판 앞 따로 도는 장면)에서 같은 렌더러의 하위 클래스(`ui/intro/cold_open_dragon.gd`, 대본 가짜 용)가 어머니의 넋을 삼킨다. `dragon_renderer` 무리에서 빠져 `dragon_cinematics` 가 못 찾고 `Events.dragon_*` 를 안 낸다 | "자홍 = 용 = 위험" 첫 배움, 시뮬 0(N D-N2·D-N3) |
