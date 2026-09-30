# 도구 라이선스

Apple SDK는 Xcode 및 Apple SDK 사용 조건을 따릅니다. 피치 모니터의 외부 패키지 고지는
이 디렉터리와 앱 번들의 `ThirdPartyNotices.txt`에 보존합니다. 피아노 음원 고지도 앱 번들에 포함합니다.

- SwiftLint 0.65.1: [SwiftLintPlugins 0.65.1](https://github.com/SimplyDanny/SwiftLintPlugins/releases/tag/0.65.1)이
  사용하는 [배포본](https://github.com/realm/SwiftLint/releases/tag/0.65.1)의 LICENSE를 `SwiftLint-0.65.1.txt`에 보존했습니다.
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

## 피아노 음원

FreePats YDP Grand Piano SF2, 2016-08-04 배포본에서 C2~B6과 고정 타건 세기 100에
필요한 레이어 1개와 샘플 21개만 포함합니다. Hibiki에서 사용하지 않는 샘플 100개를
제거하고 건반 범위를 제한했습니다. 남은 샘플의 PCM 데이터와 재생 설정은 원본 그대로입니다.
음원 크기는 112.91MiB에서 20.68MiB로 줄었습니다.
타건 세기를 변경하려면 해당 세기에 필요한 레이어를 원본에서 다시 포함해야 합니다.
재생 시 전체 음높이를 15센트 내려 A4를 440Hz에 가깝게 맞춥니다.
[배포 파일](https://freepats.zenvoid.org/Piano/YDP-GrandPiano/YDP-GrandPiano-SF2-20160804.tar.bz2)의
`YDP-GrandPiano-20160804.txt`를 `YDP-GrandPiano-readme.txt`로 보존합니다.
원본 녹음은 Dr. Mikhail Krishtal과 Zenph Studios 팀이 제작했으며,
Roberto가 FreePats용 SoundFont를 제작했습니다.
[CC BY 3.0](https://creativecommons.org/licenses/by/3.0/)으로 배포됩니다.
제작자, 출처 및 라이선스 고지를 앱의 `ThirdPartyNotices.txt`에도 포함합니다.
[제작 페이지](https://freepats.zenvoid.org/Piano/acoustic-grand-piano.html)

- 원본 tar.bz2 SHA-256: `d243dc3e182a60df2a16e92828c1821cf3eb5748b45e2e2bdcfa9cf7af056026`
- 원본 SF2 SHA-256: `8757076aecf80abdad1e8f8f6168370399b06f94481796986e6e75ceca09ad21`
- 번들 SF2 SHA-256: `8608d746de7974c2354c62ff77ec31f1b912f402e38aa58a7bac5dac2926326d`
- 재생성: `python3 scripts/trim-piano.py ORIGINAL.sf2 Packages/HibikiCore/Sources/HibikiCore/Resources/YDP-GrandPiano-20160804.sf2`
- SwiftPM 리소스 번들에 SF2 하나를 포함합니다. 다운로드 경로는 앱에 없습니다.
