# Hibiki

오프라인 아이폰 연습 앱입니다. 튜너 → 건반 → 메트로놈 탭을 제공합니다.
튜너는 내장 마이크로 단일음의 음 이름·주파수와 이동식 눈금을 표시합니다.
건반은 C2~B6의 YDP 그랜드피아노 기준음을 재생하며, 건반을 좌우로 밀어 음역을 이동합니다.
메트로놈은 40~200 BPM과
한 마디 2·3·4·5·6박을 지원합니다. 딸깍 하나가 한 박이며 첫 박을 강조합니다.

## 실행

1. Xcode 27.0 (27A266a)을 설치하고 `Hibiki.xcodeproj`를 엽니다.
2. `Hibiki` 스킴과 iOS 26 이상 아이폰 시뮬레이터를 선택합니다.
3. Run(⌘R)을 실행합니다.

개인 아이폰에 설치하려면 Xcode Settings → Accounts에 Apple 계정을 추가합니다.
`Hibiki` 타깃의 Signing & Capabilities에서 개인 Team을 선택하고, 필요한 경우
Bundle Identifier를 고유한 값으로 변경합니다. 자동 서명을 유지합니다.
아이폰을 Mac과 연결하고 기기를 신뢰한 뒤 Developer Mode를 켭니다.
실행 대상을 해당 아이폰으로 선택하여 Run을 실행합니다. 저장소에 개인 Team이나
인증서를 넣지 않습니다. iPhone 17에서 설치와 건반 재생을 확인했습니다.

앱 실행과 탭 전환에는 인터넷 연결이 필요하지 않습니다. 개발 도구의 최초 설치에는
네트워크가 필요합니다. 앱은 선택한 탭을 메모리에 유지하며, 완전히 종료하면
튜너로 초기화합니다.

## 검사

도구 버전은 `scripts/tool-versions.env`에 고정되어 있습니다.
Xcode 27.0에 포함된 Swift 6.4와 swift-format을 사용합니다.
SwiftLint 0.65.1은 루트의 도구 전용 `Package.swift`에 고정한 SwiftLintPlugins로 실행합니다.

```sh
scripts/check.sh
```

`check.sh`는 버전 확인, 포맷, 린트 뒤 iOS 시뮬레이터에서 두 가지 `xcodebuild test`를
실행합니다. 코어 패키지 테스트, 그리고 앱 빌드와 앱 단위 테스트 및 UI 테스트입니다.
기본 테스트 장치는 iPhone 17 Pro / iOS 26.5입니다. 다른 설치된 장치는 다음과 같이
지정할 수 있습니다.

```sh
HIBIKI_TEST_DESTINATION='platform=iOS Simulator,id=SIMULATOR-UUID' scripts/check.sh
```

작업 중에는 `swift test --package-path Packages/HibikiCore --filter AppControllerTests`로
공개 제어 경계를 Mac에서 빠르게 검사합니다. `#if os(iOS)` 테스트는 여기서 빠집니다.
CI는 없으며 `check.sh`가 유일한 검증입니다.
포맷을 적용하려면 다음 명령을 실행합니다.

```sh
xcrun swift-format format --in-place --recursive Package.swift Hibiki HibikiTests HibikiUITests \
  Packages/HibikiCore/Package.swift Packages/HibikiCore/Sources Packages/HibikiCore/Tests
```

## 구조

```
Hibiki/                 앱 (SwiftUI 화면, 아이콘, Info.plist)
HibikiTests/            앱 단위 테스트 (앱 호스트)
HibikiUITests/          UI 테스트
Packages/HibikiCore/    코어 패키지 (오디오, 상태, 테스트)
Package.swift           도구 전용 (SwiftLintPlugins)
Hibiki.xcodeproj
```

Xcode 프로젝트는 저장소에 직접 포함되어 있습니다. 별도 생성 도구가 필요하지 않습니다.
앱은 로컬 `Packages/HibikiCore`를 연결하고, 코어는 AudioKit 5.7.2,
SoundpipeAudioKit 5.7.4, AudioKitEX 5.7.0에 의존합니다. 전이 의존성을 포함한
해결 버전은 `Packages/HibikiCore`와 Xcode의 `Package.resolved`에 고정되어 있습니다.

[도구 라이선스](licenses/README.md)를 참조합니다.
