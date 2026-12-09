# HOME-01-001 꼬끼 · Rive 버전 · v2

`../prototype`(웹)의 캐릭터와 터치 인터랙션을 Rive로 그대로 옮긴 프로젝트예요. Rive CLI 프로젝트라서 `scene.rml`(장면)과 `mascot.luau`(엔진 스크립트)가 원본이고, `.riv`는 여기서 빌드해요.

> v2: 길게 누르기·연타를 빼고, 시선은 캐릭터를 누른 채 끌 때만 따라가요. 말풍선은 모션 토큰(대사 바뀜 medium1 300ms, 들썩 medium2 420ms, 모두 overshoot)을 써요. 이전 버전은 `../rive`(v01)에 그대로 있어요.

> v3 (2026-12-02): 앱 연결을 더했어요. 대사는 이제 앱이 `line1`·`line2`로 정하고, 스크립트는 탭해도 대사를 바꾸지 않고 3.2초 뒤 기본 대사로 되돌리지도 않아요. 탭하면 `tapped`로 앱에 알리고, 앱은 `tap`으로 같은 반응을, `hopScale`로 폴짝 높이를 정해요. 대사가 바뀌면 말풍선이 0.86 → 1.06 → 1, 투명도 0.6 → 1로 톡 튀어요(300ms · overshoot · 기준점 85%/100%, 도중에 또 바뀌면 처음부터). 폰트는 Pretendard 원본 전체예요.

- Rive 에디터: https://editor.rive.app/file/kk-kkokki-home-v03/2767324 (v03 · 이전 v02: 2763736) (backtooth 워크스페이스 · Personal Files)
- 앱용 파일: `dist/kk_kkokki_home_v03.riv` — 서명됨. 유료 플랜으로 다시 `--publish`해서 Rive 워터마크가 없어요(2026-12-02).

## 파일

| 경로 | 내용 |
| --- | --- |
| `scene.rml` | 아트보드 `HomeMascot`(260×170, v2에서 긴 대사가 잘리지 않게 넓힘): 말풍선(Pretendard, 글자 길이에 맞춰 늘어남, 오른쪽 아래 꼬리) + 캐릭터 72×110. Figma SVG를 `rive svg`로 바꾼 도형 |
| `mascot.luau` | 엔진. 웹 `createMascot` / `MASCOT_CONFIG`를 한 줄씩 옮겼어요. 숫자는 맨 위 `C` 표에 모여 있어요 |
| `fonts/` | Pretendard Regular·Bold **원본 전체**(v3). 앱이 어떤 한글 대사를 넣어도 글자가 빠지지 않아요. 대신 `.riv`가 약 3MB예요 |
| `rive.yaml` | 프로젝트 이름과 계정 파일 연결(`push.fileId`) |
| `AGENTS.md`, `CLAUDE.md` | Rive CLI가 만든 에이전트용 안내 |

## 동작

| 트리거 | 반응 |
| --- | --- |
| 대기 | 숨쉬기 2.6s, 좌우 ±1.6°, 볏·육수 스프링 2차 모션, 2.2~5s 무작위 깜빡임(25% 두 번), 두리번 |
| 누른 채 끌기 | 눈동자 최대 1.6px, 몸 최대 2.5° 기울기 (누르지 않고 움직이기만 하면 따라보지 않아요. 8px 넘게 끌고 떼면 탭이 아니에요) |
| 탭 | 준비 웅크림 → 점프(팔 78°) → 착지 눌림, 볼 빨개짐, 웃는 눈 + `tapped` 쏨. 대사는 앱이 바꿔요 |
| 대사 바뀜 (앱이 `line1`·`line2`를 씀) | 말풍선 0.86 → 1.06 → 1, 투명도 0.6 → 1 (300ms · overshoot · 기준점 85%/100%). 도중에 또 바뀌면 처음부터 |

## 앱과 주고받는 값 (ViewModel `HomeMascot`)

| 이름 | 타입 | 쓰임 |
| --- | --- | --- |
| `line1`, `line2` | string | 말풍선 첫 줄(보통) / 둘째 줄(굵게). 스크립트가 쓰고, 앱도 쓸 수 있어요 |
| `tapped` | trigger | **Rive → 앱.** 사용자가 탭해서 폴짝이 시작될 때 한 번 쏴요. 끌기로 판단되거나 이미 뛰는 중이면 쏘지 않아요. 앱은 이걸 받아 다음 탭 대사를 `line1`·`line2`에 써 주세요 |
| `tap` | trigger | **앱 → Rive.** 쏘면 탭했을 때와 같은 반응을 한 번 해요(알람 켬, 알림 권한 켜고 돌아옴 등). 이걸로는 `tapped`를 쏘지 않아요 |
| `hopScale` | number | **앱 → Rive.** 폴짝 높이 배율, 기본 1(0~2). 동작 줄이기면 0.35. 앱 `tap`·사용자 탭·스크립트가 하는 모든 폴짝에 적용돼요 |
| `bubbleOpacity` | number | 말풍선 투명도. 스크립트가 써요(대사 바뀔 때 0.6 → 1). 앱은 쓰지 마세요 |
| `blush` | number | 볼 진하기 0.5~1 (스크립트가 씀) |
| `lookX`, `lookY`, `lookActive` | number, number, boolean | 사용자가 캐릭터를 누른 채 끌어 Rive 영역 밖까지 나갔을 때, 앱이 그 손가락 좌표(아트보드 좌표)를 넘겨줘요. 누르고 있는 동안에만 `lookActive`를 켜요 |
| `idle` | number | 대기 모션 세기 0~1 (동작 줄이기 설정이면 0) |
| `speed` | number | 재생 속도 |

## 작업 방법

```bash
rive .                       # 미리보기 창 (저장하면 다시 빌드)
rive . --verify              # 빌드·Luau 타입 검사
rive . --screenshot=build/rest.png --advance=30
rive . --screenshot=build/tap.png --advance=30 --pointer=down@214,105 --advance=1 --pointer=up@214,105 --advance=12
rive push . --yes --name="변경 내용"   # 계정 파일에 새 버전으로 올리기 (rive login 필요)
rive . --publish             # 서명된 .riv (rive login 필요)
```

## 주의할 점

- **이름 내보내기**: 스크립트는 `lift`, `body`, `feet`, `comb`, `wattle`, `beak`, `eyes`, `eyes-happy`, `arm-l`, `arm-r`, `blush`, `bubble`, `mascotSlot`을 이름으로 찾아요. 이 요소들은 `exportName="true"`(에디터의 Export Name)가 켜져 있어야 해요. 꺼지면 에디터와 앱에서 아무것도 움직이지 않아요.
- **팔**: Figma에서 몸 실루엣과 한 path라, 같은 path를 클립으로 잘라 `arm-l`/`arm-r`로 돌려요. 클립 도형은 각 그룹 안에 있어야 같이 움직여요.
- **피벗**: 그룹은 모두 원점(0,0)에 있고, 스크립트의 `place()`가 피벗 기준 회전·크기를 위치로 보정해요.
- **배경**: 아트보드의 `Preview Background` Fill은 미리보기용이에요. 앱에 넣을 때 지우면 투명해져요.
- 에디터에서 확인할 때는 **Animate** 모드 → **State Machine 1** → 재생에서 눌러 보세요. Design 모드에서는 스크립트가 돌지 않아요.
