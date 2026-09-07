# 피치 모니터 실기기 시작 시 종료 수정

2026-09-07, iPhone 17 / iOS 26.6.1의 Release 설치본에서 확인했습니다.

## 재현과 원인

기본 피치 화면에 머물면 앱이 종료되고, 즉시 다른 탭으로 이동하면 유지되는 보고입니다.
기존 설치본을 다음 명령으로 실행하여 `App terminated due to signal 5`를 확인했습니다.

```sh
xcrun devicectl device process launch --device 'PCY iPhone' \
  --terminate-existing --console me.changyong.Hibiki
```

LLDB로 다시 실행해 같은 종료를 재현했습니다. 실제 오디오 큐
`RealtimeMessenger.mServiceQueue`에서 다음 스택이 발생했습니다.

```text
_dispatch_assert_queue_fail
swift_task_isCurrentExecutorWithFlagsImpl
closure #2 in PitchAudioInput.start
AVAudioNodeTap::TapMessage::RealtimeMessenger_Perform
```

MainActor 안에서 만든 마이크 tap 클로저가 actor 격리를 상속했습니다.
AVFoundation이 오디오 큐에서 클로저를 호출할 때 격리 검사가 실패했습니다.
클로저 본문의 Task가 MainActor로 전달하기 전에 종료되는 문제입니다.

## 수정과 검증 경계

실제 installTap에 전달하는 콜백을 명시적인 @Sendable 함수로 분리했습니다.
콜백은 입력 버퍼를 복사하고, MainActor Task에서 세대 번호를 확인한 다음 처리합니다.
MainActor의 분석 및 표시 상태에 직접 접근하지 않습니다.

새 테스트는 같은 콜백을 Task.detached에서 호출하고 재사용되는 PCM 버퍼로 A4를
공급합니다. 공개 앱 제어 경계에서 A4와 ±5센트 결과를 확인합니다.
이 콜백 전달 테스트는 Mac의 초기 추출 버전에서도 통과했으므로 기존 실기기 종료를
독립적으로 재현하는 테스트라고 주장하지 않습니다. @Sendable 함수 형식은 새 경계의
actor 접근을 컴파일러가 검사하도록 합니다. 원래 오류의 실패/성공 기준은 실기기 실행입니다.

수정 Release 빌드를 같은 아이폰에 설치하고 위 실행 명령을 다시 수행했습니다.
실제 마이크 입력 상태에서 프로세스가 유지되었습니다. LLDB 중단점에서
`makeMicrophoneTap`의 Task를 거쳐 `PitchAudioInput.receivePCM`이
`com.apple.main-thread`에서 실행되는 것을 확인했습니다. 중단점 제거와 detach 후에도
동일 프로세스가 유지되었습니다. 임시 앱 로그나 진단용 제품 동작은 추가하지 않았습니다.

기존 시뮬레이터 UI 검사는 입력/권한 fixture를 사용하여 이 실제 마이크 콜백을
거치지 않았습니다. 이전 자동 테스트 통과는 이 경계의 안전성을 보장하지 못했습니다.
이번 확인은 시작 시 종료 수정이며 실기기 전 음역 정확도·지연 합격 시험은 아닙니다.

최종 `scripts/check.sh`는 종료 코드 0으로 통과했습니다. 포맷·린트·시뮬레이터 빌드,
Mac 및 iOS Swift Testing 각 25개, UI 테스트 4개가 통과했습니다.
