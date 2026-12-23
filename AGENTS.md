# AGENTS.md

AI(Claude, Codex 등)가 이 저장소에서 일할 때 가장 먼저 읽는 파일이에요.

## 프로젝트

- **꼬끼오**: 친구들과 같은 시간에 일어나 미션 사진으로 기상을 인증하는 iOS 그룹 알람 앱. 디자이너 1명 + 개발자 1명.
- **이 저장소**: 꼬끼오의 모션 자료. `rive/`는 앱에 들어가는 꼬끼 Rive 파일, `ui/`는 화면 모션(하루 흐름 v7, 미션 버튼 빛줄기). 구조는 [README](README.md)를 봐요.

## 먼저 읽을 것

공통 문서는 디자인 시스템 저장소에 있어요. 여기에 복사하지 않아요.

1. [원본 지도](https://github.com/backtoooth/Kkokkio_design_system/blob/main/docs/source-map.md): 어떤 정보가 어디에 있는지. 모션의 원본 위치도 여기에 있어요.
2. [결정 로그](https://github.com/backtoooth/Kkokkio_design_system/blob/main/docs/decision-log.md): 정해진 것과 바뀐 것. '대체됨' 결정은 따르지 않아요.
3. [용어집](https://github.com/backtoooth/Kkokkio_design_system/blob/main/docs/glossary.md): 쓰는 말과 쓰지 않는 말. 캐릭터 이름은 '꼬끼'예요.

## 꼭 지킬 규칙

- 커밋·푸시는 사용자가 요청할 때만 해요.
- main이 최신이에요. 다른 브랜치의 내용을 최신으로 보지 않아요.
- 결과물의 원본은 원본 지도에 적힌 위치에 둬요. 임시 폴더나 아티팩트에만 두지 않아요.
- 같은 내용을 다른 곳에 복사하지 말고 원본 링크를 걸어요.
- 확인하지 않은 기술 내용은 "확인 필요"라고 표시해요.
- 결정이 나면 결정 로그에 한 줄 추가해요.
- 비밀번호·API 키는 어디에도 적지 않아요.
- 개발자 저장소(`leejss/kkokkio-ios`)는 읽기만 하고 고치지 않아요.

## 이름 규칙

Rive 파일, 화면 번호, 커밋 메시지 규칙은 [원본 지도 C 표](https://github.com/backtoooth/Kkokkio_design_system/blob/main/docs/source-map.md#c-이름표기-규칙)를 따라요.

## 작업 끝날 때 점검

- 결과물을 원본 위치에 커밋했나요? (커밋을 요청받았을 때)
- 결정이 있었다면 결정 로그에 적었나요?
- 버전이나 기준 파일이 바뀌었다면 원본 지도 B 표를 고쳤나요?

## 이 저장소만의 규칙

- 모션은 AI가 읽고 구현할 수 있게 **값과 코드**(시간·이징·순서 표, SwiftUI 코드)로 설명해요. 영상은 느낌 확인용이에요.
- 캐릭터(Rive)의 입력값과 상태는 따로 문서에 적지 않아요. riv 파일 안이 기준이에요.
- riv 파일의 원본은 이 저장소의 `rive/*/dist/`예요. [구글 드라이브](https://drive.google.com/drive/folders/1uHt8ekh3S8qHEOxNDe168Myn2qtPHL0Z)는 전달용 사본이에요.
- 새 버전은 새 폴더를 만들지 않고 같은 폴더에서 고쳐요. 파일 이름의 버전만 올리고, 예전 버전은 git 기록으로 남겨요.
- 폴더 안에 따로 있는 `AGENTS.md`(Rive CLI 안내)는 그 폴더에서 Rive 작업을 할 때 함께 따라요.
