# HOME-05-001 성공 꼬끼 · Rive 버전 · v2

`../prototype`(웹)의 축하하는 꼬끼와 터치 인터랙션을 Rive로 그대로 옮긴 프로젝트예요. `scene.rml`(장면)과 `mascot.luau`(엔진 스크립트)가 원본이고, `.riv`는 여기서 빌드해요. 움직이는 배경 그라데이션은 화면 쪽 일이라 여기엔 없어요 (`../src/success-mascot.js`의 `createGradientDrift`).

> v2: 길게 누르기·연타를 빼고, 시선은 캐릭터를 누른 채 끌 때만 따라가요. 말풍선은 모션 토큰(대사 바뀜 medium1 300ms, 들썩 medium2 420ms, 모두 overshoot)을 써요. 이전 버전은 `../rive`(v01)에 그대로 있어요.

> v3 (2026-12-02): 앱 연결을 더했어요. 대사는 이제 앱이 `line1`·`line2`로 정하고, 스크립트는 탭해도 대사를 바꾸지 않고 3.2초 뒤 기본 대사로 되돌리지도 않아요. 탭하면 `tapped`로 앱에 알리고, 앱은 `tap`으로 같은 반응을, `hopScale`로 폴짝 높이를 정해요. 대사가 바뀌면 말풍선이 0.86 → 1.06 → 1, 투명도 0.6 → 1로 톡 튀어요(300ms · overshoot · 기준점 85%/100%, 도중에 또 바뀌면 처음부터). 폰트는 Pretendard 원본 전체예요.

- Rive 에디터: https://editor.rive.app/file/kk-kkokki-success-v03/2767328 (v03 · 이전 v02: 2763739) (backtooth 워크스페이스 · Personal Files)
- 앱용 파일: `dist/kk_kkokki_success_v03.riv` — 서명됨. 유료 플랜으로 다시 `--publish`해서 Rive 워터마크가 없어요(2026-12-02).

## 파일

| 경로 | 내용 |
| --- | --- |
| `scene.rml` | 아트보드 `SuccessMascot`(260×170): 말풍선(첫 줄 굵게, 둘째 줄 보통) + 캐릭터 72×110. Figma SVG를 `rive svg`로 바꾼 도형 |
| `mascot.luau` | 엔진. 웹 `createSuccessMascot` / `SUCCESS_MASCOT_CONFIG`를 한 줄씩 옮겼어요 |
| `fonts/` | Pretendard Regular·Bold **원본 전체**(v3). 앱이 어떤 한글 대사를 넣어도 글자가 빠지지 않아요. 대신 `.riv`가 약 3MB예요 |
| `rive.yaml` | 프로젝트 이름과 계정 파일 연결 |

## 동작

| 트리거 | 반응 |
| --- | --- |
| 대기 (1.6초 박자) | 좌우 ±4° 흔들며 통통(2.2px), 날개 번갈아 흔들기, 눈 살짝 찡긋 → 4박마다 깡충 응원(팔 번쩍, 말풍선 들썩) |
| 누른 채 끌기 | 감은 눈이 최대 1.2px 따라가고 몸 최대 2.5° 기울기 (누르지 않고 움직이기만 하면 따라보지 않아요. 8px 넘게 끌고 떼면 탭이 아니에요) |
| 탭 | 점프 + 퍼덕, 볼 빨개짐 + `tapped` 쏨. 대사는 앱이 바꿔요 |
| 대사 바뀜 (앱이 `line1`·`line2`를 씀) | 말풍선 0.86 → 1.06 → 1, 투명도 0.6 → 1 (300ms · overshoot · 기준점 85%/100%). 도중에 또 바뀌면 처음부터 |
| `cheer` 트리거 | 깡충 응원 |

## 앱과 주고받는 값 (ViewModel `SuccessMascot`)

| 이름 | 타입 | 쓰임 |
| --- | --- | --- |
| `line1`, `line2` | string | 말풍선 첫 줄(굵게) / 둘째 줄. 연속 성공 일수는 앱이 `line1`에 써 주세요 (지금은 “5일 연속 성공!”) |
| `tapped` | trigger | **Rive → 앱.** 사용자가 탭해서 폴짝이 시작될 때 한 번 쏴요. 끌기로 판단되거나 이미 뛰는 중이면 쏘지 않아요. 앱은 이걸 받아 다음 탭 대사를 `line1`·`line2`에 써 주세요 |
| `tap` | trigger | **앱 → Rive.** 쏘면 탭했을 때와 같은 반응을 한 번 해요(알람 켬, 알림 권한 켜고 돌아옴 등). 이걸로는 `tapped`를 쏘지 않아요 |
| `hopScale` | number | **앱 → Rive.** 폴짝 높이 배율, 기본 1(0~2). 동작 줄이기면 0.35. 앱 `tap`·사용자 탭·스크립트가 하는 모든 폴짝에 적용돼요 |
| `bubbleOpacity` | number | 말풍선 투명도. 스크립트가 써요(대사 바뀔 때 0.6 → 1). 앱은 쓰지 마세요 |
| `cheer` | trigger | 앱이 쏘면 깡충 응원 |
| `cheered` | trigger | 응원할 때마다 스크립트가 쏴요. 소리·햅틱 붙일 자리 |
| `blush` | number | 볼 진하기 0.5~1 (스크립트가 씀, 양쪽 볼에 연결) |
| `lookX`, `lookY`, `lookActive` | number, number, boolean | 사용자가 캐릭터를 누른 채 끌어 Rive 영역 밖까지 나갔을 때, 앱이 그 손가락 좌표(아트보드 좌표)를 넘겨줘요. 누르고 있는 동안에만 `lookActive`를 켜요 |
| `idle` | number | 춤 세기 0~1 (동작 줄이기 설정이면 0) |
| `speed` | number | 재생 속도 |

## 작업 방법

```bash
rive .
rive . --verify
rive . --screenshot=build/tap.png --advance=30 --pointer=down@214,105 --advance=1 --pointer=up@214,105 --advance=10
rive push . --yes --name="변경 내용"
rive . --publish
```

## 주의할 점

- **이름 내보내기**: `lift`, `body`, `feet`, `arm-l`, `arm-r`, `comb`, `wattle`, `beak`, `brow`, `eyes`, `bubble`, `mascotSlot`은 `exportName="true"`가 켜져 있어야 해요.
- **팔**: Figma에서 몸 실루엣과 한 path라 같은 path를 클립으로 잘라 돌려요. 클립 도형(`clip-kks-clip-*`)은 각 그룹 안에 있어야 같이 움직여요.
- 에디터에서는 **Animate** 모드 → **State Machine 1** → 재생에서 확인하세요.
