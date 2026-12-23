# AUTH-02-001 → 002 온보딩 · Rive 버전

Lottie 두 개(`kkokki_background`, `kkokki_character`)와 SwiftUI 제목·말풍선으로 나뉘어 있던 온보딩을 **Rive 파일 하나**로 합친 프로젝트예요. 원본은 `../lottie-v01`에 그대로 있어요.

- Rive 에디터: https://editor.rive.app/file/kk-kkokki-onboarding-v02/2764923 (backtooth 워크스페이스 · Personal Files)
- 앱용 파일: `dist/kk_kkokki_onboarding_v02.riv` — 서명됨. 유료 플랜으로 다시 `--publish`해서 Rive 워터마크가 없어요(2026-12-02).
- **최종본**: [구글 드라이브](https://drive.google.com/drive/folders/1uHt8ekh3S8qHEOxNDe168Myn2qtPHL0Z) `rive 파일 › v04 › kk_kkokki_onboarding_v02.zip` 안의 파일(2026-12-01 11:41 작업, v02 폴더에도 같은 파일)이에요. `dist/`의 파일을 이 파일로 바꿨어요(2026-12-23). 레이어 이름이 빠진 내보내기 파일이라 `scene.rml`로 다시 빌드한 파일과 크기가 달라요. 앱과 주고받는 값(`Onboarding`, `tap`, `skip`, `finished`)은 같아요.
- 앱에서는 `lottie-ios`가 필요 없어져요. 꼬끼 홈 캐릭터들과 같은 Rive 런타임 하나로 돌아가요.

## 무엇이 어디로 갔나

| 원래 | Rive에서 |
| --- | --- |
| `kkokki_character.json` (60fps, 마커 intro 0–264f · idle_loop 264–600f) | 아트보드 `Onboarding`의 `Character`. 키프레임과 이징(cubic-bezier)을 그대로 옮긴 애니메이션 `Intro`(4.4초, 한 번) · `Idle Loop`(5.6초, 반복). 120fps 격자라 키 위치 차이는 4ms 이하예요 |
| `kkokki_background.json` | `Scene 1 Gradient`(그대로) + `Yellow`(#FFED76). 탭 뒤 0.25초부터 0.7초 동안 나타나요 (애니메이션 `Tap`) |
| SwiftUI 제목 2개 | `Title 1` · `Title 2` (Pretendard Bold 26/35, #111111). 1번은 0.05초 뒤 0.35초 동안 위로 8pt 사라지고, 2번은 0.75초 뒤 0.5초 동안 아래 12pt에서 올라와요 |
| SwiftUI 말풍선 4줄 | `Bubbles` › `Row 1~4`. 줄마다 34 · 40 · 31 · 37초 주기로 흘러가요(레이어 `Row 1~4`). 탭하면 말풍선이 하나씩 0.85초 동안 튀어 올랐다(16%) 떨어지고, 1.6초 뒤 모두 숨어요. 흔들림·딜레이 값은 Swift `Knock`과 같은 의사 난수예요 |
| `BubbleShape` · `.shadow` | Figma MessageBubble 외곽선 하나 + 흰 채우기 + 5% 그림자(깃털 채우기, 아래 4pt) |
| `onFinished` | 이벤트 `finished`: 인트로가 끝나 대기 반복에 들어갈 때 |

## 앱과 주고받는 값 (State Machine `Onboarding`)

| 이름 | 종류 | 쓰임 |
| --- | --- | --- |
| `tap` | trigger | 화면 어디든 누르면 파일 안에서 스스로 쏴요(투명 `Hit Area`). 앱이 대신 쏴도 돼요 |
| `skip` | trigger | **동작 줄이기**일 때 탭 대신 쏘세요. 애니메이션 없이 끝 화면(노랑 배경, 2번 제목)으로 가고 꼬끼는 바로 대기 반복이에요 |
| `finished` | event | 인트로가 끝났을 때(또는 `skip` 직후). SwiftUI의 `onFinished` 자리예요 |

접근성 문구(“화면을 탭하면 다음 장면으로 넘어가요” 등)는 Rive 밖, 앱의 `RiveView`에 붙여 주세요.

## 작업 방법

```bash
rive .                       # 미리보기 창
rive . --verify
rive push . --yes --name="변경 내용"
rive . --publish --output-dir=dist
```

## 주의할 점

- **한 번 변환하고 끝**: `scene.rml`은 Lottie에서 한 번 변환해 만든 뒤 직접 고치는 파일이에요. 변환 스크립트는 저장소에 두지 않았어요(에디터에서 고친 내용과 id를 덮어쓰지 않게).
- **그리는 순서**: Lottie는 부모(null)와 그리는 순서가 따로라서, 레이어마다 부모 체인을 복사해 Lottie 레이어 순서(앞 → 뒤)를 지켰어요. 그래서 같은 이름의 `body_squash`, `head_pose` 같은 노드가 여러 번 나오고, 애니메이션도 복사본마다 같은 키를 가져요. 손으로 고칠 때는 같은 이름 노드를 모두 같이 고쳐야 해요.
- **육수(wattle)** 는 Lottie에서 경로 모양이 바뀌는(path morph) 유일한 부분이라 꼭짓점 4개를 하나하나 키로 옮겼어요.
- **글꼴**: OkDanDan Bold(말풍선)·Pretendard Bold(제목)는 지금 문구에 쓰인 글자만 남긴 서브셋이에요. 문구를 바꾸면 전체 폰트로 바꾸거나 서브셋을 다시 만들어야 해요. 말풍선 너비는 OkDanDan 글자 폭으로 계산해 고정했어요.
- `skip` 트리거는 헤드리스 검사 도구로 쏠 수 없어 구조만 확인했어요(트리거 조건 두 개). `tap`과 `finished`는 실제로 눌러서 확인했어요.
