# 도구 라이선스

Apple SDK는 Xcode 및 Apple SDK 사용 조건을 따릅니다. 피치 모니터의 외부 패키지 고지는
이 디렉터리와 앱 번들의 `ThirdPartyNotices.txt`에 보존합니다. 음원은 아직 없습니다.

- SwiftLint 0.65.1: [배포본](https://github.com/realm/SwiftLint/releases/tag/0.65.1)의
  portable_swiftlint.zip에 포함된 LICENSE를 `SwiftLint-0.65.1.txt`에 보존했습니다.
  MIT 허가문과 저작권 고지가 포함되어 있습니다.
- swift-format 6.3.0: [603.0.0 태그](https://github.com/swiftlang/swift-format/blob/603.0.0/LICENSE.txt)의
  Apache License 2.0 및 Runtime Library Exception을 `swift-format-6.3.0.txt`에 보존했습니다.
  실행 파일은 Xcode에 포함된 버전을 사용합니다.

개발 도구는 앱 실행 파일에 포함되지 않습니다. 외부 패키지와 음원을 도입하는 기능에서는
실제 해결 버전과 배포 파일의 라이선스 및 출처 고지를 함께 보존합니다.

## 피치 입력 의존성

AudioKit 5.7.2, SoundpipeAudioKit 5.7.4, AudioKitEX 5.7.0은 직접 고정합니다.
전이 의존성은 KissFFT 1.0.0, Tonic 2.1.2입니다. 저장소와 Xcode의 Package.resolved를
함께 버전 관리합니다. 각 GitHub 배포 태그의 LICENSE/COPYING 원문을 보존했습니다.
Soundpipe의 inih BSD-3-Clause 고지도 포함합니다. 나머지는 각 파일의 MIT/BSD 고지를
따릅니다. 앱 실행에는 네트워크가 필요하지 않습니다.
