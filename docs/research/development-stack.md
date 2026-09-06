# Hibiki 개발 도구 검토

기술 스택 결정 대화의 조사 및 합의 기록입니다.

## 확인한 사실

- 로컬 명령으로 Xcode 26.6 (17F113), Apple Swift 6.3.3, swift-format 6.3.0을 확인했습니다.
- SwiftUI의 Observation 연동은 iOS 17부터 지원합니다. [Apple 문서](https://developer.apple.com/documentation/SwiftUI/Managing-model-data-in-your-app)
- Swift 6 도구 체인은 swift-format을 포함하며 포맷과 lint 명령을 제공합니다. [프로젝트 문서](https://github.com/swiftlang/swift-format)
- 로컬 기본 포맷 설정은 들여쓰기 2칸, 줄 길이 100, import 정렬을 포함합니다.
- swift-format의 라이선스는 Apache 2.0 및 Runtime Library Exception입니다. [패키지 선언](https://github.com/swiftlang/swift-format/blob/main/Package.swift)
- SwiftLint는 MIT 라이선스이며 SwiftPM 사용 시 전용 SwiftLintPlugins 저장소를 권장합니다. [SwiftLint 문서](https://github.com/realm/SwiftLint)
- SwiftLint의 weak_delegate는 선택 규칙이며 기본적으로 비활성화되어 있습니다. [규칙 문서](https://realm.github.io/SwiftLint/weak_delegate.html)
- Swift Testing은 단위 테스트에, XCTest와 XCUIAutomation은 UI 테스트에 사용할 수 있습니다. [Apple 테스트 문서](https://developer.apple.com/documentation/xcode/testing)

## 합의

상세 합의는 [개발 기반과 검사 범위](https://github.com/changyong-me/hibiki/issues/8#issuecomment-5559813782) 및 [린터와 포매터](https://github.com/changyong-me/hibiki/issues/8#issuecomment-5559819352)에 기록했습니다.

- Swift 6, SwiftUI, Observation. 건반 다중 터치에 필요한 부분은 UIKit을 사용합니다.
- 기본 Xcode 프로젝트, SwiftPM, xcodebuild. 외부 패키지 확정 버전을 저장합니다.
- swift-format과 SwiftLint를 함께 사용하고 SwiftLint 기본 규칙에 weak_delegate를 추가합니다. 중복 포맷 규칙은 끕니다. 도구 버전을 고정합니다.
- Swift Testing 단위·통합 테스트, XCTest 핵심 UI 테스트.
- GitHub Actions에서 PR의 포맷·빌드·자동 테스트를 검사합니다.

## 오디오 기반의 확인 사항

- AVAudioSession은 앱의 오디오 설정 및 중단·장치 변경 알림을 제공합니다. 기존 중단·복귀 정책을 처리하는 기반으로 사용할 수 있습니다. [Apple 문서](https://developer.apple.com/documentation/avfaudio/avaudiosession)
- AVAudioPlayerNode는 AVAudioTime으로 오디오 버퍼 재생 시점을 예약할 수 있습니다. 메트로놈 클릭의 발음 시점을 오디오 시간에 맞추는 후보입니다. [Apple 문서](https://developer.apple.com/documentation/avfaudio/avaudioplayernode)
- 구현·도구 설치·실기기 성능 검증은 이 메모에서 수행하지 않았습니다.
