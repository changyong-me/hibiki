# 피치 모니터 #11 검증

검증 환경: Xcode 26.6 (17F113), Swift 6.3.3, iOS 26.5 시뮬레이터,
macOS arm64. 실기기 마이크 시험은 수행하지 않았습니다.

## 입력과 처리

AVAudioSession의 record/measurement, 내장 마이크 우선 입력과 AVAudioEngine을 사용합니다.
시작 및 장치 변경 때 실제 입력 AVAudioFormat을 읽습니다. 이 형식의 샘플레이트를
AudioKit Settings.audioFormat에 설정한 다음 새 PitchTap 추정기를 만듭니다.
입력 형식이 PCM 전달 중 바뀌어도 추정기와 샘플 이력을 초기화합니다.

[PitchTap 5.7.4 원본](https://github.com/AudioKit/SoundpipeAudioKit/blob/5.7.4/Sources/SoundpipeAudioKit/PitchTap.swift)은
4096 샘플 hop과 20개 peak를 사용합니다. hop은 44.1 kHz에서 92.9 ms,
48 kHz에서 85.3 ms입니다. C ptrack은 두 hop의 정보를 사용합니다.
요청한 tap bufferSize를 줄여도 이 내부 hop은 줄지 않습니다.
[BaseTap 5.7.2](https://github.com/AudioKit/AudioKit/blob/5.7.2/Sources/AudioKit/Taps/BaseTap.swift)은
입력의 frameLength를 요청한 크기로 덮어쓰므로 앱은 AVAudioEngine tap에서 실제 길이를
그대로 복사하고 PitchTap.doHandleTapBlock에 전달합니다. 실제 PitchTap 분석 경로입니다.

두 PitchTap을 2048 샘플 간격으로 시작해 분석 시점을 분산합니다. 후보 주기 주변
±12%의 PCM 상관을 Accelerate로 비교하고 포물선 보간으로 주기를 정밀 보정합니다.
기본 PitchTap만 사용한 최초 검사에서 48 kHz 저음 안정 오차가 약 10~31센트였고,
하나의 tap만 사용한 배음 포함 음 변경은 최대 225 ms였습니다. 현재 보정과 분산은
이 실패를 해결합니다. 주파수·현재 RMS·추정 진폭·주기 상관을 함께 검사합니다.
무음과 백색 잡음은 유효 음으로 표시하지 않습니다.

음높이 차이가 15센트 미만이면 0.5 계수로 평활화합니다. 큰 변화와 유지 중 입력 복귀는
즉시 반영합니다. 눈금 이동은 32 ms이며 Reduce Motion에서는 이동 애니메이션을 끕니다.
유효하지 않은 입력을 처음 받은 시각부터 0.5초간 마지막 표시와 위치를 유지합니다.
콜백 자체가 사라진 경우에도 마지막 입력 후 0.5초에 표시를 흐리게 합니다.
20 ms 주기의 앱 시간 갱신이 콜백이 없는 경우를 처리합니다.

## 자동 PCM 검사

AppController 공개 경계의 표시 상태를 검사합니다. 외부 PCM 입력 어댑터만 주입하고
실제 PitchTap, 보정, 평활화, 상태 정책을 모두 실행합니다.

- 44.1/48 kHz, B0·E1·A2·A4·E5·C7 지속 정현파.
- B0~C7의 74개 반음, 내부 음의 ±20센트 편차, 연속 음 변경.
- 기본음과 2·3차 배음이 있는 입력, 큰 음정 변경, 베이스 E1·A1·D2·G2.
- 무음 0.5초 직전/직후, 백색 잡음, 유지 중 복귀, 48→44.1 kHz 장치 변경.
- 권한 요청/거부/철회/허용, 탭 이동, 비활성, 중단 및 선택된 피치 자동 복귀.
- XCUIAutomation의 A4/440 Hz 표시, 피치 탭 재진입, 권한 안내와 설정 버튼.

로컬 Debug PCM 검사에서 전체 반음 변경의 최대 안정 오차는 약 0.078센트,
최초 정확한 표시 상태까지의 샘플 시간에 해당 처리 비용과 32 ms 애니메이션을 더한
최대값은 약 137 ms였습니다. 배음 및 큰 음정 변경의 최대값은 약 194.9 ms였습니다.
처리 비용은 ProcessInfo.systemUptime으로 receivePCM 전후를 측정합니다.
전체 반음 검사에서 최대 처리 호출은 약 0.47 ms였습니다. 수치는 실행 부하에 따라 달라집니다.

이 수치에는 테스트가 직접 공급한 512 프레임 청크의 도착 간격이 포함됩니다.
실제 마이크 하드웨어 지연, AVAudioEngine이 실제로 선택하는 버퍼 크기, MainActor 대기,
디스플레이 스캔아웃은 포함되지 않습니다. 따라서 실제 아이폰의 전체 지연 합격 결과가
아닙니다. UI 갱신은 분석과 같은 MainActor에서 수행하여 분석 후 추가 dispatch는 없습니다.
실제 입력 callback에서 MainActor로 옮길 때 한 번의 비동기 전달이 있습니다.

오디오 callback에는 파일 읽기, 라이선스 로드, 추정, 평활화가 없습니다. 버퍼의 소유권을
보장하기 위한 AVAudioPCMBuffer 복사와 Task 생성은 있습니다. 이 callback의 할당 시간과
최악 지연은 실기기에서 아직 측정하지 않았습니다. 중단 시 세대 번호로 이전 콜백을 버립니다.

## 실기기 확인 범위

조용한 방의 평소 연습 위치에서 앰프 없이 각 베이스 개방현을 한 줄씩 10번 튕겨
9번 이상 ±5센트와 0.2초 목표를 함께 만족하는 기준은 사용자가 나중에 확인합니다.
이번 작업에서 실기기 시험, 설치, 배포, 후속 실험 티켓 생성은 수행하지 않았습니다.

## 검사 명령과 환경 기록

`swift build`와 단일 `PitchMonitorTests`/`PitchPCMTests`를 반복 실행했습니다.
A4 표시, 평활화, 기본 PitchTap 정확도 및 배음 변경 지연은 실패 결과를 먼저 확인한 뒤
구현을 수정했습니다. 핵심 E2E는 `-only-testing:HibikiUITests`로 별도 통과했습니다.
SwiftUI 상위 접근성 식별자가 하위 숫자 식별자를 덮어쓴 문제를 이 검사에서 수정했습니다.

외부 패키지에서 Tonic의 `Chord.swift.orig` 미처리 파일 경고가 발생합니다.
AudioKitEX는 전이 버전 고정을 위해 직접 선언되어 SwiftPM의 사용하지 않는 직접 의존성
경고가 발생합니다. 외부 코드를 수정하지 않았으며 빌드 실패는 아닙니다.

시뮬레이터의 실제 마이크를 여는 단위 테스트 호스트는 AURemoteIO 초기화 RPC timeout으로
시작 전에 종료되었습니다. 스킴 TestAction에 `HIBIKI_PITCH_FIXTURE=denied`를 명시하여
호스트 화면의 마이크 요청을 분리했습니다. 테스트는 각자 주입한 실제 PitchTap PCM
어댑터를 계속 실행합니다. UI 테스트는 tone/denied fixture를 명시적으로 선택합니다.
일반 Run과 Release 실행은 실제 마이크를 사용합니다.

최종 `scripts/check.sh` 전체 검사는 통과했습니다. swift-format strict, SwiftLint 위반 0건,
SwiftPM 빌드 및 Swift Testing 13개, 일반 시뮬레이터 빌드, iOS Swift Testing 13개,
XCUIAutomation 2개가 통과했습니다. 프로젝트 plist 구문과 git diff 공백 검사도
통과했습니다. 앱 번들의 ThirdPartyNotices.txt가 원문과 같은지도 확인했습니다.
원격 CI 실행과 push는 수행하지 않았습니다.

## 두 축 리뷰 수정

시작 고정점 74396fd2096f094197f242401b6c7e35a99d108d와 구현 커밋 bbfef5f를
두 별도 에이전트가 검토했습니다. Standards는 문서의 피치 도구 직접 주입 경로에서
표시 객체가 달라지는 P2 1건을 보고했습니다. 실패한 공개 경계 회귀 테스트를 추가하고
주입된 PitchMonitor를 표시에도 사용하도록 수정했습니다.

Spec은 상대 라벨 식별자로 인해 음 이름이 연속 이동하지 않는 P2 1건을 보고했습니다.
눈금과 라벨에 절대 MIDI 식별자·좌표를 적용했습니다. 60 Hz 화면에서 중간 위치를
그릴 시간을 두도록 이동을 32 ms로 늘리고 전체 PCM 반응 검사를 다시 통과했습니다.
추가 화면 검사에서 마스크가 라벨을 가리는 문제를 확인해 눈금 전체 높이로 수정했습니다.
초기 분석 전 진폭이 없는 후보는 제외하고, 주기성이 확인된 정수배 후보 사이에서는
기본음 후보를 우선하여 변경 후 표시 지연을 줄였습니다.

리뷰 수정 후 `scripts/check.sh`를 다시 실행하여 전체 검사를 통과했습니다.
마지막 시뮬레이터 화면에서 큰 A4, 440.0 Hz, +0 cent, 다섯 음 이름, 중앙선,
현재 음 강조와 양끝 흐림을 직접 확인했습니다.
