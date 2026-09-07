# 건반 구현 검증

대상은 스펙 #9, 티켓 #12입니다. 실기기 시험은 수행하지 않았습니다.

## 구현과 음원

- MIDI 36~95(C2~B6) 60건반, 보컬 0옥 도~4옥 시입니다. 35개 흰 건반의 전체 폭에서
  정규화 위치 0.5로 시작하며 2옥 부근을 중앙에 둡니다. UIKit 다중 터치는 발음에 사용하고
  SwiftUI의 별도 Slider만 표시 음역을 이동합니다. 위치는 AppController 실행 수명 동안 유지합니다.
- FreePats Upright Piano KW small SF2 2019-07-03 배포 파일을 실제 내려받아 원본 그대로
  SwiftPM 리소스로 포함했습니다. 배포 readme와 CC0 전문, 출처와 SHA-256은 `licenses/`에 있습니다.
  앱 ThirdPartyNotices에도 원문을 포함했습니다.
- SF2 phdr를 읽어 유일한 실제 preset `Upright piano KW`, bank 0/program 0을 확인했습니다.
  Apple API에는 program 0, melodic bankMSB 0x79, bankLSB 0으로 로드합니다.
- SF2 igen의 releaseVolEnv는 -884 timecents입니다. 원본 envelope를 그대로 사용합니다.
  실제 출력은 해제 직후 감쇠가 남고 1초 창의 마지막 1000프레임에서 1e-5 미만입니다.
  이 검사 창은 자동 검증 설정이며 제품의 감쇠 시간 요구값을 추가하지 않습니다.
- 생성 시 MainActor에서 SF2를 사전 로드합니다. 누름과 렌더 콜백에서는 파일을 읽지 않습니다.
  A4 기준 globalTuning은 0 cents입니다. 재생 session은 playback/default로 설정하므로
  마이크 권한이 필요하지 않습니다.
- 실제 Apple sampler는 같은 음의 note-off를 채널별로 격리하지 않았습니다. 동일 음의
  손가락을 추적하여 마지막 해제에만 note-off를 보냅니다. 각기 다른 음은 독립 발음합니다.

## 자동 검증

Swift Testing의 AppController 공개 경계에서 검사합니다. 실제 AVAudioEngine offline 모드,
48 kHz stereo에서 sampler를 렌더하고 왼쪽 PCM 출력을 측정합니다.

- 전 60음 출력과 기본음 주파수 성분 존재 및 기본 주기 측정: C2~B6 최대 편차 0.075센트,
  A4 440.0002 Hz(0.0008센트). 예상 주기의 ±5% 범위에서 자기상관 정점을 보간합니다.
  이 수치는 오프라인 출력의 확인 결과이며 실제 스피커 성능의 측정값이 아닙니다.
- 440 Hz와 659.255 Hz 화음의 두 성분을 Hann 창 주파수 투영으로 확인합니다.
  한 음을 해제한 후 그 성분은 사라지고 나머지 성분은 유지됩니다.
- 같은 음을 두 손가락이 누른 뒤 한 손가락만 해제해도 발음이 유지됩니다.
  20회 반복 누름·해제와 중복 시작 사건 후 잔여 발음이 없습니다.
- 탭 이탈, 비활성, 중단, 장치 변경 후 PCM이 1e-5 미만이며 눌림이 비워집니다.
  복귀만으로 재생되지 않고 새 누름에서만 출력됩니다.
- 실제 PitchAudioInput(PCM source)과 건반을 전환합니다. 피치 정지, 건반 출력 정지,
  피치 자동 재개 및 440 Hz 입력의 A4 표시 복귀를 확인합니다.
- UI E2E는 마이크 권한 거부 상태에서 두 번째 탭, 초기 중앙, 보컬 옥타브,
  스크롤바 양끝, 양끝 건반을 누르는 동안 실제 음 이름 표시와 해제, 건반 스와이프 시 위치 유지,
  탭/홈 복귀 위치 유지와 완전 종료 후 초기화를 조작합니다.

## 범위와 근거

실제 손가락 여러 개의 물리 입력, 기기 오디오 장치 연결 변경, 전화/Siri 및 스피커의
출력 지연·청감은 실기기에서 검사하지 않았습니다. 해당 중단 사건은 공개 제어 경계에
주입했습니다. 다중 발음은 실제 PCM으로, UIKit 조작은 시뮬레이터의 단일 터치 E2E로 검증합니다.

- [Apple sampler load API](https://developer.apple.com/documentation/avfaudio/avaudiounitsampler/loadsoundbankinstrument(at:program:bankmsb:banklsb:))는
  melodic bank 값과 파일 읽기·메모리 할당 때문에 실시간 스레드에서 로드하면 안 됨을 명시합니다.
- [FreePats 제작 페이지](https://freepats.zenvoid.org/Piano/acoustic-grand-piano.html)와
  [2019-07-03 배포 파일](https://freepats.zenvoid.org/Piano/UprightPianoKW/UprightPianoKW-small-SF2-20190703.7z)의
  readme에서 버전과 CC0를 확인했습니다.

2026-09-07 `scripts/check.sh` 전체 통과: 고정 도구 버전, swift-format, SwiftLint,
Swift 빌드, macOS Swift Testing 19개, iOS 시뮬레이터 빌드,
iPhone 17 Pro / iOS 26.5 Swift Testing 19개 및 UI E2E 3개.


## 두 축 리뷰

리뷰 고정점은 `f790360f5fc101491e7447b2d3d1edd40582a30e`이며 구현 커밋
`41351ca`까지 Standards와 Spec을 각각 검토했습니다.

- Standards: 문서 기준 위반 0건. P3 개선 2건을 반영했습니다. 사용되지 않는
  MIDI 채널 배정 상태를 제거하고 눌린 음 표시 문자열을 한 번 계산합니다.
- Spec: P2 검증 부족 1건을 반영했습니다. E2E에서 누르는 동안 0옥 도·4옥 시 표시를
  직접 관찰합니다. 발음 전달을 임시로 제거한 mutation 검사에서는 두 기대가 모두 실패했고,
  실제 구현에서는 통과했습니다. 임시 변경은 복원했습니다.

리뷰 반영 후 같은 `scripts/check.sh`를 다시 실행하여 모든 검사가 통과했습니다.
최종 실행: 2026-09-07 18:32 KST, macOS/iOS Swift Testing 각각 19개, UI E2E 3개.
