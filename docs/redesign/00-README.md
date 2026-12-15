# 스테이지 1 재설계 — "검은 용이 내려오는 밤"

브랜치 `redesign/stage1-dragon`. 원본은 `main`(커밋 3972cdc)에 그대로 있다.

자체 채점(6개 목표, 각 10점): 원본 15 → 지금 45(`07-scorecard.md`).

![왼쪽 원본, 오른쪽 재설계](shots/before_after.jpg)

| 문서 | 내용 |
|---|---|
| [01-diagnosis.md](01-diagnosis.md) | 원본 진단(코드 근거 + 실측 캡처), 6개 목표 점수 |
| [02-reference-analysis.md](02-reference-analysis.md) | 레퍼런스 6종 첫 스테이지 분석, 공통 패턴, 이식할 것 / 일부러 다르게 갈 것 |
| [03-stage1-timeline.md](03-stage1-timeline.md) | 이야기 한 단락, 기승전결, 분 단위 타임라인, 전조, 데이터 키 |
| [04-art-direction.md](04-art-direction.md) | 아트 디렉션 한 페이지(톤·팔레트·위협 전용 자홍·층·외곽선·실루엣·이펙트) |
| [05-dragon-boss.md](05-dragon-boss.md) | 흑룡 보스: 모습·등장·3페이즈·패턴·처치 연출 |
| [06-plan.md](06-plan.md) | 마일스톤 M1~M5와 작업 분담 |
| [07-scorecard.md](07-scorecard.md) | 마일스톤별 before/after 캡처와 자체 채점 |
| [08-external-assets.md](08-external-assets.md) | 외부 에셋이 필요한 목록 |
| [09-lessons-and-trials.md](09-lessons-and-trials.md) | 첫 판 슬로모션 수업 · 신령의 시험(전용 무대·실패) · 시험 문 열기 |
| [10-vfx-rebuild.md](10-vfx-rebuild.md) | M7 이펙트 재제작(판정 크기 사다리 · 16 방향 · 무구별 실루엣) · 고른 순간 연출 · 점지 카드 보기 그림 |
| [99-changelog.md](99-changelog.md) | 결정 기록(무엇을 왜) + 변경 기록 |

## 해 보는 법

`build/redesign_windows/neokgil_haewongut.exe` 를 더블클릭한다(2026-12-12 내보냄, git 에는 없다. 원본 빌드는 `build/windows/`). 저장 파일은 원본과 같이 쓴다. 이미 판을 한 저장에서는 콜드 오픈이 저절로 나오지 않는다 — 타이틀 → 길잡이 → 이야기 다시 보기.

또는 편집기 엔진으로:

```
C:/Users/김태양/Desktop/Godot_v4.7.2-stable_win64.exe --path C:/Users/김태양/Desktop/KoreaLike/game
```

콜드 오픈은 첫 실전 앞에서 한 번만 나온다(연습 굿판은 선택이라 새 저장에서는 '굿판 열기'를 누르면 바로 나온다). 콜드 오픈에서 판으로 이어지는 흐름을 지금 저장으로 보려면 명령 끝에 `-- --bg-window=0 --cold-open-test` 를, 새로 깐 사람처럼 처음부터 하려면 `-- --bg-window=0 --profile=새이름` 을 붙인다(원래 저장은 그대로).
`--` 뒤에 인자가 있으면 자동 시험으로 보고 창을 화면 밖에 띄우므로, 눈으로 볼 때는 `--bg-window=0` 이 꼭 있어야 한다(`game/autoload/bg_window.gd`).

## 숫자 고치는 법

- 스테이지 흐름·밀도·사건·전조·시간대·막·배너: `data/waves_stage1.json`
- 용 패턴·체력·예고 시간: `data/boss_heukryong.json`
- 고친 뒤 `bash tools/sync_data.sh` (data → game/data 복사)

## 확인하는 법

```
bash tools/godot_check.sh                       # 스모크
bash tools/godot_check.sh --dragon              # + 흑룡 완주 1판
SEED=2 SPEED=10 AT=30,180,360,540,630 DUR=1 STEP=0.5 LEAD=2 bash tools/vis_capture.sh mytag   # 장면 캡처
```
