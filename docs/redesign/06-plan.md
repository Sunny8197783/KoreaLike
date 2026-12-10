# 06. 마일스톤별 구현 계획

> 순서: 가독성·아트 → 전투 피드백·성장 → 시간 UI·타임라인 → 용 → 인트로. 각 마일스톤이 끝날 때마다 게임은 실행 가능해야 한다.
> 마일스톤마다: ① 구현(병렬 작업자, 파일 소유권 분리) ② 파싱·스모크 검사(`tools/godot_check.sh`) ③ 캡처(0:30·3:00·6:00·9:00·보스) ④ 6개 목표·5개 기둥으로 채점(`07-scorecard.md`) ⑤ 고침 → 재캡처, **최소 2회 반복** ⑥ 최악 장면 FPS 측정.

## M1. 가독성·아트 기초 + 스테이지 1 정리

| 작업자 | 소유 파일 | 할 일 |
|---|---|---|
| A 배경·후처리 | `run/ground.gd`, `vfx/atmosphere.gd`, `vfx/screen_fx.gd`, `shaders/occult_post.gdshader`, `vfx/red_moon.gd` | 바닥 채도 ≤0.18·명도 대비 ≤1.25:1, 소품 어둡게·작게, 그레인 끔·비네트 약하게, 시간대 색보정(`tod_keys`, 코드 기본값 + JSON 읽기), 밤에도 무당 둘레 6u 밝게 |
| B 위협 층 | `core/k.gd`(THREAT 상수 추가), `enemies/enemy_hazards.gd`, `combat/projectile_pool.gd`(적 탄), 적 탄 그리기 | 자홍 팔레트, 예고·적 탄을 후처리 뒤 CanvasLayer 6에 그림, 밝은 코어 + 자홍 링 + 어두운 외곽 |
| C 행위자 가독성 | `enemies/enemy_crowd.gdshader`, `enemies/enemy_manager.gd`(그리기 부분), 플레이어 그리기 파일, `pickups/pickup_manager.gd` | 무당 금 테 + 발밑 고리 + 최상위 z, 일반 몹 채도·명도 낮춤 + 외곽선, 피격 순백 섬광, 정예 먹 아우라, 넋 구슬 색(청록·금·연금, 빨강 폐지)·몹 위 z |
| D 잡음 정리 | `deities/trial_director.gd`, `run/run.gd`(게이트), `haewon/haewon_system.gd`, `ui/guide.gd`, `data/waves_stage1.json`(`trials_enabled`만) | 스테이지 1 시련·합일·빙의·원귀 회귀 끔(데이터 키), 화면 가운데 글 1개 규칙, guide 힌트 3개로, `_jeomji_busy` 합일 버그 |

## M2. 전투 피드백·성장

| 작업자 | 소유 | 할 일 |
|---|---|---|
| E 처치 반응 | `vfx/kill_fx.gd`, `vfx/hit_feedback.gd`, `autoload/juice.gd`, `audio/sfx_router.gd`, `pickups/pickup_manager.gd`, `enemies/enemy_manager.gd`(`_kill`·`_hit_react`) | 처치 조각·금박, 넋 구슬 분수, 처치 연속음 사다리(0.6초 창, 반음씩, 상한), 대량 처치 감지(0.25초 15+ → 40ms 정지 + 쿵), 정예·보스·치명만 흔들림, 벽사 부적(화면 일괄 처치 충격파)·초혼발(전체 흡수) 픽업 |
| F 성장 | `autoload/game.gd`(슬로모션), `run/run.gd`(틱 누산), `weapons/*`(시각 단계), `ui/levelup.gd`, 새 `vfx/power_fx.gd`, `tests/vis_probe.gd`(`atk_cover`) | 슬로모션 시스템, 레벨업 사건(0.35초 슬로 + 금빛 충격파 밀어내기 + 화음) 후 카드, 진화 사건(더 크게), 무구 시각 단계(크기·개수·궤적·광택), 무당 힘 아우라, 공격 덮음 비율 측정 |
| H 소리 | 새 `tools/synth_sfx.py`, `audio/` 새 소리 파일, `data/audio_*.json` 항목 | 레벨업·진화·대량 처치·처치 사다리·부적·포효(M4용)·심장박 합성 |

## M3. 시간 UI·타임라인

| 작업자 | 소유 | 할 일 |
|---|---|---|
| I 타임라인 | `data/waves_stage1.json`, `waves/spawn_director.gd`, `enemies/enemy_manager.gd`(진형 이동·도망) | 03 문서대로 10:00 판, `omens`·`pickups_timed`·`banners`·`hud_marks`·`tod_keys`·`geori` 키, 떼몰이 직선 행진(march), 9:30 도망·9:45 정리·흡수, 10:00 보스 훅 |
| J HUD | `ui/hud.gd`, `ui/ui_copy.gd`, `waves/wave_presenter.gd` | 상단 큰 시계 + "용이 내려오기까지" 진행 바 + 사건 아이콘 + "다음: 정예 0:24", 막 배너·전조 문구, 글 위계 정리 |
| K 음악·분위기 | `audio/music_director.gd`, `audio/ambience.gd`, `data/audio_jangdan.json` | 막별 장단 상승, 9:30 저역 통과 + 심장박, 정적, 보스 큐 데이터화 |

## M4. 용 보스

| 작업자 | 소유 | 할 일 |
|---|---|---|
| L 용 시뮬 | `enemies/enemy_bigs.gd`(새 Kd), `data/enemies.json`, 새 `data/boss_heukryong.json`, spawn_director 보스 부분 | 머리 + 마디 18개 슬롯, 피해 합산, 3페이즈·전환·압박, 패턴 10종(예고 0.8~1.2초), 굿청 9u→7u, 소환, 봇 회피 |
| M 용 그리기·연출 | 새 `vfx/dragon_renderer.gd`(+셰이더), 새 `vfx/dragon_cinematics.gd`, `ui/hud.gd` 보스 바 | 코드 도형 용, 등장 3초, 전환 연출, 처치(슬로·연쇄 폭발·흰 용 승천·어머니 넋)→결과 화면, 화면 밖 머리 표지 |

## M5. 인트로·마무리

| 작업자 | 소유 | 할 일 |
|---|---|---|
| N 프롤로그 | 새 `run/prologue_director.gd`, `scenes/main.gd`, `ui/title.gd`, `ui/intro/*` | 콜드 오픈 8초(길게 누르면 건너뜀), 조작 ≤ 8초, 0:12·0:25·0:45 한 줄 자막, 타이틀 인트로 카드는 메뉴 "이야기 다시 보기"로 |
| O 글·결과 | `ui/ui_copy.gd`, `ui/result.gd`, 튜토리얼 문구 | "역려"→"흑룡", "20분"→"10분", 결과 화면 문구 |
| 검증 | `tools/godot_check.sh` | 인트로·튜토리얼·보스 검사 갱신, 전체 완주 봇 3회, FPS 최악 측정 |

## 위험과 대응

- **무기 발사 격자 = 장단 BPM**(`beat.gd:149-160`): 막 BPM을 바꾸면 DPS가 바뀐다 → M3에서 무구 DPS를 BPM에 무관하게 맞추거나 측정해서 보정.
- **`waves_stage1` 이름이 17개 파일에 박힘** → 파일 이름 유지, 내용만 교체.
- **웹 성능**: 화면 적 150+ → M2·M3 끝에 400마리 강제 스폰 최악 측정.
- **저장 구조**: 바꾸지 않는다(새 키 추가 없음). 보스 id가 바뀌어도 기록 사전에 새 항목이 생길 뿐이다.
