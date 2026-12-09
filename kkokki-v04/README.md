# 꼬끼 · Rive 한 파일 버전 · v04 (`kk_kkokki_v04`)

v03의 상태별 꼬끼 파일 5개(home · wake · success · sleep · sad)를 **한 파일**로 합친 버전이에요.
움직임(엔진 스크립트)은 v03 그대로고, 달라진 점은 다섯 가지예요.

1. **한 파일, 값 하나로 상태 바꾸기** — 앱은 `state` 숫자만 바꾸면 돼요.
2. **상태 바꾸기 모션이 Rive 안에** — E1 mascotSwap(웅크림 → 바꿔 끼움 + 먼지 퐁 → 펴짐)을 Rive가 해요.
3. **말풍선 없음** — 말풍선은 앱이 그려요. 놓을 자리는 [기준 좌표](#말풍선-기준-좌표)로 드려요.
4. **배경 투명** — v03의 미리보기 배경(Preview Background, #F5F5F5)을 뺐어요.
5. **새 그림** — 디자이너가 다시 그린 SVG(character_ver.01_261203)로 바꿨어요. 머리·몸·팔·발이 따로 나뉘어 있어서 볏이 흔들리거나 폴짝 뛰어도 틈이 생기지 않아요. 색은 이전 파일과 같게 맞췄어요(볏·턱볏 #F52828, 부리·발 #FDD73C, 배 #EDEBEB, 볼 #FFDCDC). sleep은 앉은 자세, wake는 한쪽 눈 윙크예요.

- 앱용 파일: `dist/kk_kkokki_v04.riv` (서명됨, 워터마크 없음)
- 에디터용 파일: `dist/kk_kkokki_v04.rev` (Rive 에디터에서 열기)
- 원본(RML 프로젝트): 이 폴더 전체 (`*.rml` 장면 + `*.luau` 스크립트)
- Rive 에디터: https://editor.rive.app/file/kk-kkokki-v04/2769971 (backtooth 워크스페이스 · Personal Files)

## 상태 (`state`)

| 값 | 이름 | 아트보드 | 화면 | v03 파일 |
| --- | --- | --- | --- | --- |
| 0 | home | `HomeMascot` | 기상 대기 홈 | `kk_kkokki_home_v03` |
| 1 | wake | `WakeMascot` | 기상 홈(인증시간) | `kk_kkokki_wake_v03` |
| 2 | success | `SuccessMascot` | 인증 완료 홈(성공) | `kk_kkokki_success_v03` |
| 3 | sleep | `SleepMascot` | 알람 꺼짐 · 알림 권한 꺼짐 | `kk_kkokki_sleep_v03` |
| 4 | sad | `SadMascot` | 인증 완료 홈(실패) | `kk_kkokki_sad_v03` |

앱은 `Kkokki` 아트보드(기본)를 띄우고 `state`만 바꿔요. 나머지 다섯 아트보드는 부품이에요.

## 상태 바꾸기 모션 (E1 mascotSwap, 웹 프로토타입 `swapPose`와 같음)

| 단계 | 내용 | 시간 · 이징 |
| --- | --- | --- |
| 1. 웅크림 | 지금 꼬끼가 (1, 1) → (가로 1.16, 세로 0.74) | 220ms · accelerate (short2) |
| 2. 바꿔 끼움 | 새 꼬끼로 바뀌고(`shown`이 `state`와 같아짐), 발밑에서 먼지 7개가 위로 부채꼴로 퍼지며 작아지고(1 → 0.3) 사라짐. 노랑 #FFE45C · 흰색 번갈아, 지름 8 | 620ms · decelerate (long2) |
| 3. 펴짐 | (1.16, 0.74) → (0.9, 1.12) @45% → (1, 1) | 520ms · decelerate (long1) |

- 크기 기준점은 꼬끼 발밑 가운데 (70, 160).
- **처음 화면을 열 때는 모션 없이** 바로 그 상태로 보여요. 첫 프레임 전에 `state`를 써 두세요.
- 바꾸는 도중에 `state`가 또 바뀌면, 바꿔 끼울 때 가장 마지막 값으로 바뀌어요.
- 동작 줄이기(`idle` = 0)면 단계마다 최대 120ms, 먼지는 없어요.

## 앱과 주고받는 값 (ViewModel `Kkokki`, 모든 상태가 같이 써요)

| 이름 | 타입 | 방향 | 쓰임 |
| --- | --- | --- | --- |
| `state` | number | 앱 → Rive | 0 home · 1 wake · 2 success · 3 sleep · 4 sad. 바꾸면 위의 모션으로 바뀌어요 |
| `shown` | number | Rive → 앱 | 지금 보이는 상태. 웅크림이 끝나 바꿔 끼우는 순간 `state`와 같아져요. 앱이 말풍선 내용을 바꿀 타이밍으로 써도 돼요 |
| `tapped` | trigger | Rive → 앱 | 사용자가 꼬끼를 탭해서 폴짝이 시작될 때 한 번. 끌기·이미 뛰는 중이면 쏘지 않아요. 앱은 받아서 다음 대사를 말풍선에 써요 |
| `tap` | trigger | 앱 → Rive | 탭과 같은 반응을 한 번 (알람 켬, 권한 켜고 돌아옴 등). `tapped`는 쏘지 않아요 |
| `hopScale` | number | 앱 → Rive | 폴짝 높이 배율, 기본 1 (0~2). 동작 줄이기면 0.35 |
| `talk` | trigger | 앱 → Rive | **새로 생김.** 앱이 말풍선 대사를 바꿀 때 쏘면 부리가 0.6초 뻐끔거려요 (v03에서 대사가 바뀔 때 하던 동작). wake는 늘 외치는 중이라 반응하지 않아요 |
| `cheer` | trigger | 앱 → Rive | wake: 날개 번쩍 응원(사진 찍기 버튼) · success: 깡충 응원. 다른 상태에서는 무시해요 |
| `crowed` | trigger | Rive → 앱 | wake에서 "꼬끼오!" 외치기가 시작될 때 (소리·햅틱·말풍선 들썩용) |
| `cheered` | trigger | Rive → 앱 | success에서 깡충 응원할 때 (말풍선 들썩용) |
| `lookX`, `lookY`, `lookActive` | number, number, boolean | 앱 → Rive | 누른 채 끌어 Rive 영역 밖으로 나갔을 때 손가락 좌표(아트보드 좌표). 누르는 동안만 `lookActive` |
| `idle` | number | 앱 → Rive | 대기 모션 세기 0~1. 동작 줄이기면 0 |
| `speed` | number | 앱 → Rive | 재생 속도 |
| `blush`, `z1`~`z3`, `tear`, `poseSX`, `poseSY` | number | Rive 내부 | 스크립트가 쓰는 값이에요. 앱은 건드리지 마세요 |

v03에서 빠진 값: `line1`, `line2`, `bubbleOpacity`(말풍선), `showBubble`(sleep), `left`(wake — 응원 대사 `좋아, 찰칵! / 오늘 미션 성공하자꼬`는 이제 앱 말풍선이 보여줘요).

## 말풍선 기준 좌표

말풍선은 앱이 그리고, **Rive 화면 위의 한 점에 말풍선을 맞춰 붙이는 방식**이에요. 좌표는 `Kkokki` 아트보드(140×170)의 왼쪽 위를 (0, 0)으로 잰 값이고, 다섯 상태 모두 같아요. 같은 내용이 `bubble-anchor.json`에도 있어요.

| 점 | 좌표 (pt) | 비율 (가로 ÷ 140, 세로 ÷ 170) | 뜻 |
| --- | --- | --- | --- |
| 말풍선 오른쪽 위 모서리 | (30, 50) | (0.2143, 0.2941) | 말풍선 몸통의 오른쪽 위를 여기에 맞춰요. 꼬끼 상자 왼쪽 위에서 4pt 왼쪽 — v03과 같은 자리 |
| 꼬리 끝 | (-2.5, 103) | (-0.0179, 0.6059) | v03 말풍선(두 줄)의 꼬리 끝. Rive 뷰 바로 왼쪽 바깥 |
| 꼬끼 상자 | x 34 · y 50 · 72×110 | | 꼬끼 그림 자리 |

앱에서 쓰는 법: Rive 뷰가 화면에서 (뷰X, 뷰Y)에 W×H 크기로 놓였다면, 말풍선 오른쪽 위 = (뷰X + W × 0.2143, 뷰Y + H × 0.2941). 말풍선은 이 점에서 왼쪽·아래로 그려져요. 대사가 바뀔 때 톡 튀는 크기 기준점은 말풍선의 85% / 100%(오른쪽 아래, 꼬리 쪽)예요.

## 파일

| 경로 | 내용 |
| --- | --- |
| `kkokki.rml` | 앱이 쓰는 `Kkokki` 아트보드(140×170, 배경 없음) + 공용 ViewModel. 상태별 꼬끼 5개를 같은 자리에 겹쳐 넣고, 감독 스크립트를 얹어요 |
| `director.luau` | 감독: `state`를 보고 `shown`·`poseSX`·`poseSY`를 써요(웅크림 → 바꿔 끼움 → 펴짐), 먼지를 그려요 |
| `home.rml` … `sad.rml` | 상태별 꼬끼 아트보드(부품). 새 그림(character_ver.01_261203)을 부위 이름(lift·body·comb …)대로 나눠 넣었어요. 꼬끼 자리는 x 34, y 50 |
| `home.luau` … `sad.luau` | 상태별 엔진(v03 그대로, 부위 기준점만 새 그림에 맞춤). 자기 상태가 보일 때만 움직이고 터치·트리거를 받아요. 안 보일 때는 그림(`mascot`)을 멀리 치워 둬요 |
| `fonts/Pretendard-Bold-Zzz.otf` | sleep의 Zzz 글자용으로 `Z`·`z`만 남긴 Pretendard Bold (3KB). 대사 글꼴은 이제 필요 없어요 |
| `bubble-anchor.json` | 말풍선 기준 좌표 |

## 작업 방법

```bash
rive .                                    # 미리보기 창 (ViewModel 패널에서 state를 바꿔 보세요)
rive . --verify
rive . --publish --output-dir=dist        # 앱용 .riv
rive . --rev=dist/kk_kkokki_v04.rev       # 에디터용 .rev
```

## 주의할 점

- 에디터에서 보기: 부품 아트보드(`HomeMascot` · `WakeMascot` · `SuccessMascot` · `SleepMascot` · `SadMascot`)를 열면 상태별 꼬끼가 각각 보이고, 재생하면 그 꼬끼 혼자 움직여요.
- `Kkokki` 아트보드는 멈춰 있을 때 home만 보여요. 다른 상태를 보려면 **재생(▶)한 채로** ViewModel 패널에서 `state`를 0~4로 바꾸세요. 스크립트는 재생 중에만 돌아서, 멈춘 상태에서 값만 바꾸면 꼬끼가 바뀌지 않아요.
- 감독 스크립트는 값(`shown`·`poseSX`·`poseSY`)만 쓰고, 각 꼬끼가 그 값을 읽어 스스로 숨고 웅크려요. 그래서 안 보이는 꼬끼는 터치도 트리거도 받지 않아요.
- 헤드리스 테스트(`rive . --commands`)는 한 번 실행에 첫 `screenshot`만 제대로 찍혀요. 프레임마다 따로 실행해서 찍으세요.
- Rive 스크립트에서 그린 Path·Paint는 같은 프레임에 다시 고치면 안 돼서, 먼지는 점마다 새로 만들어 그려요.
