# HOME-05-001 인증시간 꼬끼 · Rive 버전 · v2

`../prototype`(웹)의 깨우는 꼬끼와 터치 인터랙션을 Rive로 그대로 옮긴 프로젝트예요. `scene.rml`(장면)과 `mascot.luau`(엔진 스크립트)가 원본이고, `.riv`는 여기서 빌드해요.

> v2: 길게 누르기·연타를 빼고, 시선은 캐릭터를 누른 채 끌 때만 따라가요. 말풍선은 모션 토큰(대사 바뀜 medium1 300ms, 들썩 medium2 420ms, 모두 overshoot)을 써요. 이전 버전은 `../rive`(v01)에 그대로 있어요.

- Rive 에디터: https://editor.rive.app/file/kk-kkokki-wake-v02/2763738 (backtooth 워크스페이스 · Personal Files)
- 앱용 파일: `dist/kk_kkokki_wake_v02.riv` — 서명됨. 무료 플랜이라 Rive 시작 화면 워터마크가 들어 있어요. 최종본은 Cadet 이상 플랜에서 다시 `--publish` 하세요.

## 파일

| 경로 | 내용 |
| --- | --- |
| `scene.rml` | 아트보드 `WakeMascot`(260×170): 말풍선(첫 줄 빨간 굵게 #D02223, 둘째 줄 보통) + 캐릭터 72×110. Figma SVG를 `rive svg`로 바꾼 도형 |
| `mascot.luau` | 엔진. 웹 `createWakeMascot` / `WAKE_MASCOT_CONFIG`를 한 줄씩 옮겼어요. 숫자는 맨 위 `C` 표에 모여 있어요 |
| `fonts/` | Pretendard Regular·Bold. **지금 대사와 숫자에 쓰인 글자만** 남긴 서브셋이에요. 다른 문구를 쓰려면 전체 폰트로 바꿔야 해요 |
| `rive.yaml` | 프로젝트 이름과 계정 파일 연결(`push.fileId`) |

## 동작

| 트리거 | 반응 |
| --- | --- |
| 대기 (2.8초 주기) | 들이마시며 몸·고개 들기 → “꼬끼오!” 외치기(부리 크게, 고개 ±4° 7Hz, 날개 퍼덕, 볏·육수 출렁, 말풍선 들썩) → 발 번갈아 구르기. 외치는 중엔 깜빡이지 않음 |
| 누른 채 끌기 | 눈동자 최대 1.6px, 몸 최대 2.5° 기울기 (누르지 않고 움직이기만 하면 따라보지 않아요. 8px 넘게 끌고 떼면 탭이 아니에요) |
| 탭 | 점프 + 날개 빠르게 퍼덕 + 한 번 더 외치기, 대사 “{left} 남았다꼬!” 등 → 3.2s 뒤 복귀 |
| `cheer` 트리거 (사진 찍기 버튼) | 외치기를 잠깐 멈추고 날개를 번쩍 든 채 깡충 “좋아, 찰칵!” |

## 앱과 주고받는 값 (ViewModel `WakeMascot`)

| 이름 | 타입 | 쓰임 |
| --- | --- | --- |
| `line1`, `line2` | string | 말풍선 첫 줄(빨간 굵게) / 둘째 줄 |
| `left` | string | 남은 인증 시간 문구(예: `8분`, `40초`). 대사의 `{left}`에 들어가요. 앱이 타이머에 맞춰 써 주세요 |
| `cheer` | trigger | 앱이 쏘면 응원 동작 (사진 찍기 버튼) |
| `crowed` | trigger | 외치기가 시작될 때마다 스크립트가 쏴요. 소리·햅틱 붙일 자리 |
| `blush` | number | 볼 진하기 0.5~1 (스크립트가 씀) |
| `lookX`, `lookY`, `lookActive` | number, number, boolean | 사용자가 캐릭터를 누른 채 끌어 Rive 영역 밖까지 나갔을 때, 앱이 그 손가락 좌표(아트보드 좌표)를 넘겨줘요. 누르고 있는 동안에만 `lookActive`를 켜요 |
| `idle` | number | 대기 모션 세기 0~1 (동작 줄이기 설정이면 0 → 깨우기 루프 멈춤) |
| `speed` | number | 재생 속도 |

## 작업 방법

```bash
rive .                       # 미리보기 창
rive . --verify
rive . --screenshot=build/tap.png --advance=30 --pointer=down@214,105 --advance=1 --pointer=up@214,105 --advance=10
rive . --screenshot=build/cheer.png --advance=5 --data=cheer=1 --advance=14
rive push . --yes --name="변경 내용"
rive . --publish
```

## 주의할 점

- **이름 내보내기**: 스크립트가 찾는 `lift`, `body`, `foot-l`, `foot-r`, `arm-l`, `arm-r`, `head`, `face`, `eyes`, `eye-arc`, `brow`, `beak`, `wattle`, `comb`, `bubble`, `mascotSlot`은 `exportName="true"`(에디터의 Export Name)가 켜져 있어야 해요.
- **머리와 얼굴**: Figma 순서상 배 위에 얼굴(부리·육수)이 그려져야 해서 `head`와 `face`를 따로 두고, 스크립트가 같은 움직임을 둘 다에 줘요.
- **팔**: 이 화면의 꼬끼는 팔이 따로 된 path라 클립이 없어요.
- 에디터에서는 **Animate** 모드 → **State Machine 1** → 재생에서 확인하세요.
