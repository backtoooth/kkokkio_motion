# HOME-01-001 꼬끼 · Rive 버전 · v2

`../prototype`(웹)의 캐릭터와 터치 인터랙션을 Rive로 그대로 옮긴 프로젝트예요. Rive CLI 프로젝트라서 `scene.rml`(장면)과 `mascot.luau`(엔진 스크립트)가 원본이고, `.riv`는 여기서 빌드해요.

> v2: 길게 누르기·연타를 빼고, 시선은 캐릭터를 누른 채 끌 때만 따라가요. 말풍선은 모션 토큰(대사 바뀜 medium1 300ms, 들썩 medium2 420ms, 모두 overshoot)을 써요. 이전 버전은 `../rive`(v01)에 그대로 있어요.

- Rive 에디터: https://editor.rive.app/file/kk-kkokki-home-v02/2763736 (backtooth 워크스페이스 · Personal Files)
- 앱용 파일: `dist/kk_kkokki_home_v02.riv` — 서명됨. 지금 워크스페이스가 무료 플랜이라 Rive 시작 화면 워터마크가 들어 있어요. 앱에 넣을 최종본은 Cadet 이상 플랜에서 다시 `--publish` 하세요.

## 파일

| 경로 | 내용 |
| --- | --- |
| `scene.rml` | 아트보드 `HomeMascot`(260×170, v2에서 긴 대사가 잘리지 않게 넓힘): 말풍선(Pretendard, 글자 길이에 맞춰 늘어남, 오른쪽 아래 꼬리) + 캐릭터 72×110. Figma SVG를 `rive svg`로 바꾼 도형 |
| `mascot.luau` | 엔진. 웹 `createMascot` / `MASCOT_CONFIG`를 한 줄씩 옮겼어요. 숫자는 맨 위 `C` 표에 모여 있어요 |
| `fonts/` | Pretendard Regular·Bold. **지금 대사에 쓰인 글자만** 남긴 서브셋이라, 다른 문구를 쓰려면 전체 폰트로 바꿔야 해요 |
| `rive.yaml` | 프로젝트 이름과 계정 파일 연결(`push.fileId`) |
| `AGENTS.md`, `CLAUDE.md` | Rive CLI가 만든 에이전트용 안내 |

## 동작

| 트리거 | 반응 |
| --- | --- |
| 대기 | 숨쉬기 2.6s, 좌우 ±1.6°, 볏·육수 스프링 2차 모션, 2.2~5s 무작위 깜빡임(25% 두 번), 두리번 |
| 누른 채 끌기 | 눈동자 최대 1.6px, 몸 최대 2.5° 기울기 (누르지 않고 움직이기만 하면 따라보지 않아요. 8px 넘게 끌고 떼면 탭이 아니에요) |
| 탭 | 준비 웅크림 → 점프(팔 78°) → 착지 눌림, 볼 빨개짐, 웃는 눈, 말풍선 대사 변경 → 3.2s 뒤 복귀 |

## 앱과 주고받는 값 (ViewModel `HomeMascot`)

| 이름 | 타입 | 쓰임 |
| --- | --- | --- |
| `line1`, `line2` | string | 말풍선 첫 줄(보통) / 둘째 줄(굵게). 스크립트가 쓰고, 앱도 쓸 수 있어요 |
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
