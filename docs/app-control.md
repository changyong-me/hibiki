# 앱 제어 경계

`Sources/HibikiCore/AppController.swift`의 `AppController`가 주요 통합 테스트 공개 경계입니다.
SwiftUI는 이 객체의 Observation 상태를 읽고 `select`와 `setActive`를 호출합니다.
`HibikiApp`은 앱 실행 동안 객체를 한 번 소유합니다. 상태를 디스크에 저장하지 않습니다.

## 도구 연결

각 기능은 `ToolController`를 구현합니다. `HibikiApp`이 소유하는 `AppSession`에서
하나의 `AudioSession`을 만들고 세 오디오 구현에 주입합니다. 이 입력과 출력을
`AppController`에 전달하면 각 도구가 기본 등록됩니다. `tools`에는 도구 객체를
직접 주입할 수 있습니다. `AppController.pitch`에서 피치 표시 상태를 읽습니다.

제어 계층은 다음 사건을 도구로 전달합니다.

- 최초 연결: 앱 비활성 상태와 각 도구의 선택 여부.
- 탭 선택: 이전 도구 선택 해제와 새 도구 선택. 같은 탭 재선택은 무시합니다.
- 앱 활성 변경: 모든 도구에 활성 여부 전달. SwiftUI의 scenePhase에 연결되어 있습니다.
- `interruptionBegan`, `interruptionEnded(shouldResume:)`, `audioRouteChanged`: 모든 도구에
  외부 사건 전달. `AudioSession.connect(to:)`가 AVAudioSession 알림을 연결합니다. 피치 모니터는
  활성·선택·권한·중단 상태에 따라 자동 재개합니다.

도구는 선택 여부·활성 여부를 보관하고 각 기능의 정책에 따라 오디오를 제어합니다.
화면은 오디오 엔진을 직접 소유하거나 호출하지 않습니다. 앱 제어 객체는 MainActor에서
접근합니다. 실시간 오디오 콜백은 후속 오디오 어댑터에서 안전하게 상태를 전달해야 합니다.

## 오디오 세션 관리

`AudioSession`은 record/playback 설정, 활성화·비활성화, 자체 변경 알림 판별을
함께 소유합니다. 입력·출력은 시작할 오디오 동작과 실패 시 정리 동작을 전달합니다.
세션 활성화와 오디오 시작이 모두 성공해야 해당 객체의 사용을 확정합니다.
실패하면 오디오를 먼저 정리하고 세션 비활성화를 시도한 뒤 원래 오류를 전달합니다.
이미 사용 중인 객체의 추가 발음은 세션을 다시 설정하지 않습니다.

정지 시 각 입력·출력이 오디오를 먼저 정리한 뒤 세션을 반환합니다. 현재 사용 객체와
다른 객체의 반환은 무시하므로 비선택 도구의 정리가 선택 도구의 세션을 끄지 않습니다.
다른 객체가 사용 중인 세션을 시작하려는 요청은 오류로 반환합니다.

오프라인 출력과 PCM 입력은 기본적으로 독립된 오프라인 세션을 사용합니다.
세션을 명시적으로 주입하면 오프라인 오디오에서도 동일한 소유권 전환을 검증할 수 있습니다.
실시간 입력·출력을 별도로 만들 때의 기본값은 `AudioSession.shared`입니다.
알림의 categoryChange·override 제외와 도구별 재개 정책은 그대로 유지합니다.

## 외부 입력과 시간

`now` 인자는 단조 증가 시간(초)을 제공합니다. 기본값은 시스템 가동 시간입니다.
테스트는 수동 시간을 반환하는 클로저를 주입하여 사건의 시각을 제어할 수 있습니다.
실제 오디오 클록과 예약은 오디오 기능에서 연결합니다.

후속 기능은 이 제어 계층에 사용자 조작 및 입력 전달용 공개 메서드와 표시 상태를
추가합니다. 테스트에서는 입력 오디오 어댑터와 시간을 주입하고 이 공개 메서드로
조작합니다. 표시 상태와 외부 출력 오디오를 검증합니다. 도구의 내부 호출 순서나
비공개 상태는 테스트 계약으로 사용하지 않습니다. `advanceTime`은 주입한 시간에 따라 무음 표시를 갱신합니다. 피치 테스트는 PCM 입력,
표시 상태, 권한과 수명주기를 이 경계에서 검증합니다. UI 테스트는 앱 실행·탭 순서·
전환·복귀·완전 종료 후 초기화 및 피치 표시·권한 안내를 검증합니다.

## 건반

`keyboardOutput`에 사전 로드한 `PianoAudioOutput`을 주입합니다. `pressKey(_:touch:)`와
`releaseKey(touch:)`는 손가락별 고유 식별자를 받습니다. 동일 음을 여러 손가락이 누르면
마지막 해제까지 발음을 유지합니다. `keyboard.keys`, `pressedNotes`, `errorMessage`,
`scrollPosition`을 화면에서 읽고 `scrollKeyboard(to:)`로 별도 스크롤바 위치를 바꿉니다.
누름은 선택·활성 상태이며 중단 중이 아닐 때만 받습니다. 모든 중단 사건은 발음과
눌림을 정리합니다. 복귀는 기존 음을 다시 누르지 않습니다.

출력 어댑터의 `offline: true`와 `render(seconds:)`는 같은 AVAudioUnitSampler와 번들
SF2의 외부 PCM 출력을 제공합니다. 테스트의 사용자 조작은 AppController를 통과합니다.
UIKit 화면은 터치 시작과 종료만 전달하며 이동을 스크롤로 바꾸지 않습니다.

## 메트로놈

`metronomeOutput`에 `MetronomeAudioOutput`을 전달합니다. `setMetronomeBPM(_:)`은
문자열을 검증하고 성공 여부를 반환합니다. `adjustMetronomeBPM(by:)`,
`setMetronomeMeter(_:)`, `startMetronome()`, `stopMetronome()`을 화면에서 호출합니다.
`metronome`의 `bpm`, `meter`, `isPlaying`, `position`, `errorMessage`를 읽습니다.
`position`은 0부터 시작하며 정지 시 nil입니다. `advanceTime()`은 오디오 플레이어의
샘플 클록에서 화면 위치를 갱신하고 미래 버퍼를 보충합니다. 오디오 시작과 박 계산은
UI 타이머의 호출 간격에 의존하지 않습니다. 6/8은 클릭 두 박과 화면 위치 여섯 개입니다.
오프라인 `render(seconds:)`는 실제 플레이어 출력과 제어된 오디오 시간을 제공합니다.
