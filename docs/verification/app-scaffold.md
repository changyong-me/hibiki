# 앱 골격 #10 검증

검증일: 2026-09-07. 대상: #9의 명세 중 #10 앱 골격 범위.

## 환경과 결과

실제 로컬 출력에서 Xcode 26.6 (17F113), Swift 6.3.3, swift-format 6.3.0,
SwiftLint 0.65.1을 확인했습니다. 시뮬레이터 SDK와 런타임은 iOS 26.5이며
배포 대상은 iOS 26.0입니다. 테스트 장치는 iPhone 17 Pro입니다.

`scripts/bootstrap-tools.sh` 및 `scripts/check.sh`가 통과했습니다.

- swift-format strict 검사: 통과.
- SwiftLint strict 검사: 위반 0건.
- SwiftPM 빌드: 통과.
- SwiftPM Swift Testing: 3개 통과.
- 일반 iOS 시뮬레이터 빌드: 통과.
- iOS Swift Testing: 3개 통과.
- XCTest UI 흐름: 1개 통과. 최초 화면, 탭 순서와 이동, 앱 복귀 시 선택 유지,
  완전 종료 후 피치 모니터 초기화를 실제로 조작했습니다.
- 프로젝트 plist 구문, 검사 셸 구문, git diff 공백 검사: 통과.

Swift Testing의 초기 상태·탭 이동·상태 유지 슬라이스는 실패한 테스트를 먼저 실행한 뒤
최소 구현을 추가했습니다. 중간에 `swift build`와 단일 테스트 모음을 반복 실행했습니다.

## 구현 중 확인한 환경 동작

Swift 6.3.3은 SwiftUI Binding setter에 MainActor 메서드 참조를 직접 전달했을 때
IR 생성 중 충돌했습니다. 명시적 클로저로 같은 동작을 연결한 뒤 빌드가 통과했습니다.
Debug는 Xcode 기본 프로젝트 방식으로 ONLY_ACTIVE_ARCH를 사용하여 앱과 SwiftPM
패키지의 테스트 아키텍처를 맞춥니다.

시뮬레이터 복귀 직후 UI 요소가 존재해도 즉시 터치할 수 없는 경우가 있었습니다.
UI 테스트는 탭의 isHittable 조건을 기다립니다. 한 번의 재실행에서는 SpringBoard가
테스트 러너 시작을 Busy로 거절했습니다. 시뮬레이터를 다시 부팅하고 전체 검사를
실행하여 통과했습니다.

## 확인 범위

GitHub `macos-26` 러너의 공개 이미지 목록에서 Xcode 26.6 (17F113)과 iOS 26.5
시뮬레이터 제공을 확인했습니다. CI는 로컬과 같은 버전 파일과 검사 스크립트를 사용합니다.
[러너 이미지 목록](https://github.com/actions/runner-images/blob/main/images/macos/macos-26-Readme.md).
이번 작업은 push와 PR 생성을 포함하지 않아 원격 Actions 실행 결과는 없습니다.

개인 아이폰 서명·설치 및 실기기 오디오 실험은 실행하지 않았습니다. 현재 앱에는
외부 네트워크 호출과 외부 패키지·음원이 없으며, 실제 측정·재생 기능은 구현하지 않았습니다.
