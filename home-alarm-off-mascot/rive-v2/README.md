# HOME-01-001 알람 꺼짐 꼬끼 · Rive 버전 · v2

`../prototype`(웹)의 조는 꼬끼(v2 엔진)를 Rive로 옮긴 프로젝트예요. `scene.rml`(장면)과 `mascot.luau`(엔진 스크립트)가 원본이고, `.riv`는 여기서 빌드해요.

> v2 규칙: 길게 누르기(기지개)·연타(투덜 깨기)는 없어요. 시선은 캐릭터를 누른 채 끌 때만 따라가요. 말풍선은 모션 토큰 medium1 300ms · overshoot로 튀어나와요.

> v3 (2026-12-02): 앱 연결을 더했어요. 대사는 이제 앱이 `line1`·`line2`로 정하고, 스크립트는 탭해도 대사를 바꾸지 않고 3.2초 뒤 기본 대사로 되돌리지도 않아요. 탭하면 `tapped`로 앱에 알리고, 앱은 `tap`으로 같은 반응을, `hopScale`로 폴짝 높이를 정해요. 대사가 바뀌면 말풍선이 0.86 → 1.06 → 1, 투명도 0.6 → 1로 톡 튀어요(300ms · overshoot · 기준점 85%/100%, 도중에 또 바뀌면 처음부터). 폰트는 Pretendard 원본 전체예요.

- Rive 에디터: https://editor.rive.app/file/kk-kkokki-sleep-v03/2767329 (v03 · 이전 v02: 2763752) (backtooth 워크스페이스 · Personal Files)
- 앱용 파일: `dist/kk_kkokki_sleep_v03.riv` — 서명됨. 유료 플랜으로 다시 `--publish`해서 Rive 워터마크가 없어요(2026-12-02).

## 파일

| 경로 | 내용 |
| --- | --- |
| `scene.rml` | 아트보드 `SleepMascot`(260×170): 말풍선(두 줄 모두 보통 굵기) + 캐릭터 72×110 (Figma Character 1980:7381, 그림 72×104라 `ViewBox` 노드가 y=6). Figma SVG를 `rive svg`로 바꾼 도형 |
| `mascot.luau` | 엔진. 웹 `createSleepMascot` / `SLEEP_MASCOT_CONFIG`(v2)를 한 줄씩 옮겼어요. 숫자는 맨 위 `C` 표에 모여 있어요 |
| `fonts/` | Pretendard Regular·Bold **원본 전체**(v3). 앱이 어떤 한글 대사를 넣어도 글자가 빠지지 않아요. 대신 `.riv`가 약 3MB예요 |
| `rive.yaml` | 프로젝트 이름과 계정 파일 연결(`push.fileId`) |

## 동작

| 트리거 | 반응 |
| --- | --- |
| 대기 | 앉아서 졸기: 4.2초 느린 숨(세로 ±3%, 날숨에 고개 2.6° 숙임, 부리 +6%), 좌우 ±1.2° 6.5초. 7~11초마다 꾸벅(1.6초에 걸쳐 고개 7° 떨어졌다 화들짝, 볏·육수 출렁, 발 움찔). 머리 오른쪽 위로 Zzz 3개가 3.6초 주기로 22pt 떠오름 |
| 탭 | 움찔하며 앉은 채 폴짝(초속 150pt), 눈 60% 뜸 → 1.7초 뒤 다시 감고 졸기, Zzz 잠깐 사라짐 + `tapped` 쏨. 대사는 앱이 바꿔요 (v3: 잠꼬대 대사 때 눈을 뜨지 않던 분기는 대사를 앱이 정하게 되면서 뺐어요) |
| 대사 바뀜 (앱이 `line1`·`line2`를 씀) | 말풍선 0.86 → 1.06 → 1, 투명도 0.6 → 1 (300ms · overshoot · 기준점 85%/100%). 도중에 또 바뀌면 처음부터 |
| 누른 채 끌기 | 자는 중엔 몸만 최대 1.5° 기울고, 깨어 있으면 눈동자도 최대 1.2pt 따라가요 (누르지 않고 움직이기만 하면 반응 없음. 8pt 넘게 끌고 떼면 탭이 아니에요) |

## 앱과 주고받는 값 (ViewModel `SleepMascot`)

| 이름 | 타입 | 쓰임 |
| --- | --- | --- |
| `line1`, `line2` | string | 말풍선 첫 줄 / 둘째 줄 |
| `tapped` | trigger | **Rive → 앱.** 사용자가 탭해서 폴짝이 시작될 때 한 번 쏴요. 끌기로 판단되거나 이미 뛰는 중이면 쏘지 않아요. 앱은 이걸 받아 다음 탭 대사를 `line1`·`line2`에 써 주세요 |
| `tap` | trigger | **앱 → Rive.** 쏘면 탭했을 때와 같은 반응을 한 번 해요(알람 켬, 알림 권한 켜고 돌아옴 등). 이걸로는 `tapped`를 쏘지 않아요 |
| `hopScale` | number | **앱 → Rive.** 폴짝 높이 배율, 기본 1(0~2). 동작 줄이기면 0.35. 앱 `tap`·사용자 탭·스크립트가 하는 모든 폴짝에 적용돼요 |
| `bubbleOpacity` | number | 말풍선 투명도. 스크립트가 써요(대사 바뀔 때 0.6 → 1). 앱은 쓰지 마세요 |
| `showBubble` | boolean | 기본 true. **알림 권한 꺼짐 화면에서는 false**로 두면 말풍선이 사라져요 (그 화면은 HelpBubble을 앱이 따로 띄워요) |
| `blush` | number | 볼 진하기 0.5~1 (스크립트가 씀) |
| `lookX`, `lookY`, `lookActive` | number, number, boolean | 사용자가 캐릭터를 누른 채 끌어 Rive 영역 밖까지 나갔을 때, 앱이 그 손가락 좌표(아트보드 좌표)를 넘겨줘요. 누르고 있는 동안에만 `lookActive`를 켜요 |
| `idle` | number | 대기 모션 세기 0~1 (동작 줄이기 설정이면 0 → 숨·꾸벅·Zzz 멈춤) |
| `speed` | number | 재생 속도 |
| `z1`, `z2`, `z3` | number | Zzz 투명도. 스크립트가 쓰는 값이라 앱은 건드리지 않아요 |

## 작업 방법

```bash
rive .                       # 미리보기 창
rive . --verify
rive . --screenshot=build/tap.png --advance=30 --pointer=down@214,115 --advance=1 --pointer=up@214,115 --advance=10
rive push . --yes --name="변경 내용"
rive . --publish --output-dir=dist
```

## 주의할 점

- **이름 내보내기**: 스크립트가 찾는 `lift`, `body`, `head`, `comb`, `wattle`, `beak`, `arm-l`, `arm-r`, `foot-l`, `foot-r`, `eyes-open`, `eyes-closed`, `z1`~`z3`, `bubble`, `mascotSlot`은 `exportName="true"`가 켜져 있어야 해요.
- **뜬 눈과 Zzz**: Figma에는 감은 눈만 있어서, 뜬 눈(타원 2개)과 Zzz(Pretendard Bold 글자)는 프로토타입에서 추가한 그림이에요. 디자인이 확정되면 이 두 그룹만 바꾸면 돼요.
- **투명도**: Rive 스크립트는 노드 투명도를 직접 바꿀 수 없어서, Zzz는 ViewModel 숫자(`z1`~`z3`)에 투명도를 묶어 두고 스크립트가 그 값을 써요.
- 에디터에서는 **Animate** 모드 → **State Machine 1** → 재생에서 확인하세요.
