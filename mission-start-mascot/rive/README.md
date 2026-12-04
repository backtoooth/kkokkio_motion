# 미션 시작 꼬끼 · Rive 버전 · v01

미션 시작 화면(HOME-02-001)에서 알람이 울리듯 몸을 흔드는 꼬끼예요. 웹 프로토타입 CSS(`ms-shake` + 부위별 흔들기)를 그대로 Rive 타임라인으로 옮겼어요. `scene.rml`이 원본이고, `.riv`는 여기서 빌드해요. 스크립트(Luau)는 쓰지 않았어요.

- 앱용 파일: `dist/kk_mission_start_v01.riv` (`--publish`로 빌드. 스크립트가 없어서 서명할 게 없고, 그대로 앱에서 써요)
- 원본 그림: `src/mission-start-mascot-layers.svg` (Figma 1791:6158 ‘기상알림 1’, 283×398) → `rive svg`로 변환한 도형. 레이어 순서 그대로예요

## 파일

| 경로 | 내용 |
| --- | --- |
| `scene.rml` | ViewModel `MissionStart` + 아트보드 2개 |
| ├ 아트보드 `MissionStart` (331×446) | **앱이 쓰는 아트보드.** 배경 투명. `Mascot`을 품고, 재생 속도(`speed`)만 연결해요 |
| └ 아트보드 `Mascot` (331×446) | 그림과 모션. 283×398 그림을 (24, 24)에 둬서 회전해도 잘리지 않아요. 타임라인 `Loop`(2.2초 반복), `Rest`(모두 0°), State Machine 1 |
| `src/` | Figma에서 뽑은 SVG (빌드에는 안 들어가요, `rive.yaml`의 `exclude`) |
| `rive.yaml` | 프로젝트 이름 `kk_mission_start_v01`, 기본 아트보드 `MissionStart` |

**앱 배치**: 아트보드 `MissionStart`(331×446)를 화면 **(36, 202)**에 놓으세요. 그림은 아트보드 안 (24, 24)에 있어서 화면 (60, 226)에 와요 — 프로토타입과 같은 자리예요. 크기를 바꾸지 말고 1:1로 그려 주세요.

## 동작

모두 한 번에 2.2초 반복(120fps 타임라인, 264프레임). 각도는 CSS와 같아요(+ = 시계 방향).

| 부위 | 피벗(그림 좌표) | 키 | 보간 |
| --- | --- | --- | --- |
| 몸 전체 `shake` | (141.5, 358.2) = 50% 90% | 0% 0 · 4.1% −2.5° · 12.3% 2.5° · 20.4% −2° · 28.6% 1.5° · 32.7% 0 · 100% 0 | 구간마다 linear |
| 볏 `comb` | (135, 108) | 0% 0 · 7% 6 · 15% −7 · 23% 6 · 31% −5 · 39% 3.5 · 47% −2 · 55% 1 · 63% 0 · 82% −1.2 · 100% 0 | 구간마다 ease-in-out |
| 육수 `wattle` | (150, 326) | 0% 0 · 4% 0 · 11% −8 · 19% 7 · 27% −6 · 35% 5 · 44% −3 · 53% 1.5 · 62% 0 · 85% 1 · 100% 0 | 〃 |
| 오른팔 `arm-r` | (190, 318) | 0% 0 · 6% 14 · 14% −6 · 22% 12 · 30% −4 · 40% 6 · 50% 0 · 75% 2 · 100% 0 | 〃 |
| 왼팔 `arm-l` | (93, 318) | 0% 0 · 3% 0 · 9% −14 · 17% 6 · 25% −12 · 33% 4 · 43% −6 · 53% 0 · 78% −2 · 100% 0 | 〃 |

- 부위는 몸 흔들기 안에서 같이 돌아요(CSS처럼 중첩).
- 피벗은 `xxx-pivot` 그룹(피벗 위치에 놓인 Node)이 돌고, 그 안의 `comb`·`wattle`·`arm-l`·`arm-r` 그룹은 SVG 그대로예요.
- 키 프레임은 120fps 격자에 맞춰 반올림했어요(최대 ±4ms).

| 상태 | 반응 |
| --- | --- |
| `shaking` = true | `Loop`를 계속 반복 |
| `shaking` = false | 지금 자세에서 220ms(ease-in-out) 동안 쉬는 자세(모두 0°)로 돌아가 멈춤 |
| 다시 true | 쉬는 자세에서 `Loop`를 처음부터 다시 시작 |
| `reduced` = true | 바로 쉬는 자세, 움직임 없음. `shaking`보다 우선 |

## 앱과 주고받는 값 (ViewModel `MissionStart` · State Machine `State Machine 1`)

| 이름 | 타입 | 기본값 | 쓰임 |
| --- | --- | --- | --- |
| `shaking` | boolean | true | 흔들기. **스누즈 타이머가 보이는 동안 false**, 돌아오면 true |
| `reduced` | boolean | false | 동작 줄이기(접근성) 설정이면 true → 쉬는 자세로 고정 |
| `speed` | number | 1 | 재생 속도 배수. 2면 2배 빠르게. `shaking=false`일 때 220ms 복귀도 같은 배수로 빨라지거나 느려져요 |

앱은 기본 인스턴스(`Default`)를 아트보드 `MissionStart`의 State Machine 1에 자동 바인딩하면 돼요. `Mascot`은 부모의 데이터를 그대로 이어받아요.

## 작업 방법

```bash
export PATH=/root/.rive/bin:$PATH
rive .                                   # 미리보기 창
rive . --verify
rive inspect . --summary
rive . --screenshot=build/on.png --advance=0.27s
rive . --screenshot=build/off.png --data=shaking=false --advance=1s
rive . --screenshot=build/reduced.png --data=reduced=true --advance=1s
rive . --publish --output-dir=dist       # → dist/kk_mission_start_v01.riv
```

## 주의할 점

- `--commands`로 여러 장을 찍을 때, 장면이 멈춘 상태(쉬는 자세)에서 두 번째 스크린샷은 빈 화면으로 나와요(CLI 캡처 특성, 파일 문제 아님). 멈춘 상태는 한 번 실행에 한 장만 찍으세요.
- 그림을 바꾸려면 Figma SVG를 다시 `rive svg`로 변환해서 각 그룹 안의 Shape만 바꾸세요. 피벗 Node와 id(`0:201`, `0:210`, `0:220`, `0:230`, `0:240`)는 애니메이션이 가리키고 있어요.
- 에디터에서는 **Animate** 모드 → **State Machine 1** → 재생에서 확인하세요.
