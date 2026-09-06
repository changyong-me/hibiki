# Hibiki 오디오 스택 한정 조사

조사일: 2026-09-06. 기술 스택 결정 티켓을 위한 추천 후보이며 확정 ADR은 아닙니다. iOS 26 이상, Swift 네이티브, 오프라인 개인 앱을 전제로 합니다. 피치 모니터는 마이크 단일음 B0~C7, ±5센트, 0.2초 반응 목표이며 베이스 앰프는 없습니다. 건반의 피아노 기준음은 C2~B6 다중발음과 noteOff 이후 짧은 release가 필요합니다. 여기의 음명은 과학적 음높이 표기이며, CONTEXT.md의 보컬 옥타브 표기와 구분합니다.

개발 기반은 Swift 6·SwiftUI·Observation, SwiftPM, swift-format·SwiftLint, Swift Testing·XCTest, GitHub Actions에 합의된 상태입니다. 외부 오디오 라이브러리 사용도 허용됩니다. 아래 추천은 이 전제에서 남은 오디오 결정만 다룹니다.

## 초기 검토안 — 이후 결정 대화에서 수정

피치 모니터는 **AVAudioEngine 입력 + 직접 작성한 YIN 계열 추정기**, 피아노 기준음은 **AVAudioUnitSampler + 번들 SF2**를 우선 후보로 추천합니다. 직접 추정하면 분석 창, 갱신 간격, 신뢰도 판정, 저음의 옥타브 오류 처리를 요구에 맞게 조절할 수 있습니다. 계산 비용과 추정 품질은 직접 검증해야 합니다. AudioKit/SoundpipeAudioKit PitchTap은 비교 후보로 유지할 근거가 있으나, 공개 API의 조절 범위와 공개 테스트만으로 이번 목표를 입증할 수 없습니다.

이 추천은 아래 소스 분석에 따른 판단입니다. 두 경로 모두 무앰프 베이스의 B0 입력에서 ±5센트와 0.2초 달성을 보장하지 않습니다. 구현, 패키지 설치·해결, 음원 설치, 실기기 시험, 이슈 쓰기는 수행하지 않았습니다.

## 현재 릴리스, SwiftPM, 활동

GitHub REST API의 `releases/latest`와 기본 브랜치 최신 커밋을 조회했습니다. 릴리스 날짜와 커밋 날짜는 UTC입니다. 패키지 선언은 아래 릴리스 태그에서 직접 읽었습니다.

| 후보 | 현재 릴리스 | SwiftPM 선언과 호환 근거 | 최근 활동 근거 |
| --- | --- | --- | --- |
| AVAudioEngine / AVAudioUnitSampler | Apple OS·SDK 제공 프레임워크이며 별도 패키지 버전은 없습니다. | AVFAudio/AVFoundation 시스템 API를 사용합니다. 외부 SwiftPM 패키지는 필요하지 않습니다. | [AVAudioEngine 문서](https://developer.apple.com/documentation/avfaudio/avaudioengine), [Sampler 문서](https://developer.apple.com/documentation/avfaudio/avaudiounitsampler)에서 현재 API를 제공합니다. 공개 저장소 커밋 지표는 없습니다. |
| AudioKit | [5.7.2, 2026-03-31](https://github.com/AudioKit/AudioKit/releases/tag/5.7.2) | [Package.swift](https://github.com/AudioKit/AudioKit/blob/5.7.2/Package.swift): tools 5.9, iOS 13 이상, 외부 패키지 의존성 없음. | [2026-07-26 커밋](https://github.com/AudioKit/AudioKit/commit/c358c15fdcdd0e78c4b4988f5c532c7cfb5c2eeb) |
| SoundpipeAudioKit | [5.7.4, 2026-04-15](https://github.com/AudioKit/SoundpipeAudioKit/releases/tag/5.7.4) | [Package.swift](https://github.com/AudioKit/SoundpipeAudioKit/blob/5.7.4/Package.swift): tools 5.5, iOS 13 이상, C++14. AudioKit ≥5.6.0, AudioKitEX ≥5.5.0, KissFFT ≥1.0.0, Tonic ≥2.0.0의 각 다음 메이저 미만 범위. | [2026-04-15 커밋](https://github.com/AudioKit/SoundpipeAudioKit/commit/68c59e21c554b0047bc545ff511ed4e79afb5bcd) |
| AudioKitEX: 전이 의존성 | [5.7.0, 2026-04-02](https://github.com/AudioKit/AudioKitEX/releases/tag/5.7.0) | [Package.swift](https://github.com/AudioKit/AudioKitEX/blob/5.7.0/Package.swift): tools 5.5, iOS 13 이상, C++14, AudioKit ≥5.7.1 및 <6.0.0. | [2026-05-14 커밋](https://github.com/AudioKit/AudioKitEX/commit/a581bdb61a3a45d70be0a67b5c654c007465fdb8) |

세 패키지는 2026년 릴리스·커밋 활동이 있습니다. 선언상 위 버전 조합과 iOS 26 배포 대상은 양립합니다. tools 버전은 최소 도구 버전이며 Swift 6 언어 모드의 동시성 검사나 Xcode 26 빌드 성공을 뜻하지 않습니다. 이번 조사에서는 실제 패키지 해결과 빌드를 하지 않았으므로 호환성의 확인 범위는 선언까지입니다. 활동 날짜도 향후 유지보수 응답 시간을 보장하지 않습니다.

## 코드 라이선스

- AudioKit, SoundpipeAudioKit, AudioKitEX의 해당 릴리스 루트 라이선스는 MIT입니다. 복사·수정·배포를 허용하며 저작권 및 허가문 보존을 요구합니다. [AudioKit MIT](https://github.com/AudioKit/AudioKit/blob/5.7.2/LICENSE), [SoundpipeAudioKit MIT](https://github.com/AudioKit/SoundpipeAudioKit/blob/5.7.4/LICENSE), [AudioKitEX MIT](https://github.com/AudioKit/AudioKitEX/blob/5.7.0/LICENSE)
- 전이 의존성의 현재 기본 브랜치 표시는 [KissFFT BSD-3-Clause](https://github.com/AudioKit/KissFFT/blob/main/COPYING), [Tonic MIT](https://github.com/AudioKit/Tonic/blob/main/LICENSE)입니다. 설치·해결을 하지 않아 실제로 선택될 태그별 고지 목록은 미확정입니다.
- Soundpipe의 [ptrack.c 헤더](https://github.com/AudioKit/SoundpipeAudioKit/blob/5.7.4/Sources/Soundpipe/modules/ptrack.c)는 Csound에서 추출한 코드이며 Victor Lazzarini와 Miller Puckette의 기여를 명시합니다. 루트 MIT 표기와 이 출처를 함께 기록합니다. 이번 한정 조사는 포함된 모든 C 소스의 권리 이력까지 확인한 배포 감사는 아닙니다.
- Apple API는 Apple SDK 조건으로 사용하는 시스템 프레임워크입니다. 직접 작성하는 추정기는 외부 구현 코드의 라이선스를 자동으로 상속하지 않습니다. YIN 논문 공개와 특정 YIN 구현 코드의 재배포 허가는 별도입니다.

## PitchTap의 실제 경로와 저음 한계

1. [PitchTap.swift, 5.7.4](https://github.com/AudioKit/SoundpipeAudioKit/blob/5.7.4/Sources/SoundpipeAudioKit/PitchTap.swift)는 `PitchTracker`를 만들고, [PitchTracker.mm](https://github.com/AudioKit/SoundpipeAudioKit/blob/5.7.4/Sources/CSoundpipeAudioKit/PitchTracker.mm)은 `sp_ptrack`을 호출합니다. 이 경로는 YIN이 아닙니다. 저장소에 별도 `Yin.c`가 존재하는 사실로 PitchTap을 YIN이라고 분류하면 안 됩니다.
2. Swift 초기화의 기본 `bufferSize`는 4096입니다. 내부 생성은 `akPitchTrackerCreate(UInt32(Settings.audioFormat.sampleRate), 4096, 20)`으로 고정됩니다. 공개 `bufferSize`만 바꾸어 내부 hop 4096이나 peak 수 20을 바꿀 수 없습니다. callback queue는 main으로 지정되어 있어 UI 부하도 지연 검증에 포함해야 합니다. 소스: 위 PitchTap.swift.
3. [ptrack.c](https://github.com/AudioKit/SoundpipeAudioKit/blob/5.7.4/Sources/Soundpipe/modules/ptrack.c)는 `winsize = 2 * hop`, `MAXWINSIZ = 8192`, `MINFREQINBINS = 5`, `hzperbin = sr / (4 * hop)`을 사용합니다. 따라서 **하한 검사만 계산하면** hop 4096에서 44.1kHz 약 13.46Hz, 48kHz 약 14.65Hz입니다. B0 약 30.87Hz는 이 검사 범위 안입니다. 이 수치는 실제 유효 음역이나 정확도 보증이 아닙니다. 후보 피크·배음 선택과 입력 품질도 영향을 줍니다.
4. 같은 소스에서 계산한 hop 시간은 44.1kHz 약 92.9ms, 48kHz 약 85.3ms이며, 창 8192의 길이는 각각 약 185.8ms, 170.7ms입니다. 창 전체 길이를 그대로 최초 응답 지연으로 단정할 수 없습니다. 입력·tap 전달·분석·평활화·화면 갱신을 포함한 200ms는 별도 측정값이 필요합니다.
5. 내부 sample rate는 실제 callback buffer의 format에서 직접 읽지 않고 `Settings.audioFormat.sampleRate`에서 가져옵니다. 경로 변경 때의 실제 형식과 추정기 형식 일치를 확인해야 합니다. 또한 ptrack은 유효 후보가 없으면 직전 `cps`를 유지할 수 있으므로, 주파수 값만으로 새 음 검출을 판단하기 어렵습니다. 소스: 위 PitchTap.swift와 ptrack.c.
6. [C 테스트](https://github.com/AudioKit/SoundpipeAudioKit/blob/5.7.4/Tests/CSoundpipeAudioKitTests/PitchTrackerTests.mm)는 44.1kHz의 440Hz 사인파 1초를 분석하고 주파수 허용 오차 0.1Hz를 검사합니다. [Swift 테스트](https://github.com/AudioKit/SoundpipeAudioKit/blob/5.7.4/Tests/SoundpipeAudioKitTests/PitchTapTests.swift)는 440→660Hz 삼각파 변화의 알려진 출력값을 비교합니다. 이 두 테스트는 B0~C7 실물 악기·±5센트·200ms 검증이 아닙니다.

### 프로젝트 커뮤니티의 재현 보고

- [AudioKit #2869: Pitch Detection issues](https://github.com/AudioKit/AudioKit/issues/2869), 2023-10: 버전 갱신 뒤 70Hz 미만 정확도가 떨어지고 한 옥타브 높게 인식된다는 사용자 보고입니다. 관리자는 [PR #2860: Tap buffer length fix](https://github.com/AudioKit/AudioKit/pull/2860)를 연결한 뒤 이슈를 닫았습니다. PR은 2023-10-20 병합되었으며 tap callback 횟수와 buffer size의 관계를 수정했습니다. 해당 스레드에는 보고자가 B0·±5센트·200ms 재시험을 통과했다는 결과가 없습니다. 현재 버전의 결함으로 단정하지 않고 저음 회귀 사례로 사용합니다.
- [SoundpipeAudioKit #36](https://github.com/AudioKit/SoundpipeAudioKit/issues/36), 2025-02: iPhone 14 Pro Max/iOS 18.1.1에서 pitch가 100Hz에 고정되고 시뮬레이터에서는 변한다는 보고입니다. 로그에 입력 44.1kHz와 세션 48kHz가 함께 나타납니다. 이후 닫혔지만 구체적인 해결 원인과 검증 결과는 기재되지 않았습니다. sample rate 차이가 원인이라는 결론은 내리지 않습니다.
- [SoundpipeAudioKit #12](https://github.com/AudioKit/SoundpipeAudioKit/issues/12): 기타 다중음 피치 인식 요청에 관리자가 지원하지 않는다고 답했습니다. 이번 피치 모니터의 단일음 입력과 건반의 다중발음 출력을 구분하는 근거입니다.

## 직접 피치 추정 경로의 가능성과 미확인 사실

- AVAudioEngine 입력 tap으로 PCM을 받고, 분석 창과 갱신 간격을 별도로 관리하는 구성이 가능합니다. [Apple installTap](https://developer.apple.com/documentation/avfaudio/avaudionode/installtap(onbus:buffersize:format:block:))이 입력 분석용 버퍼 수신 API입니다. 직접 추정 경로에서는 신뢰도가 낮은 구간과 옥타브 후보를 다룰 책임도 앱에 있습니다.
- YIN 계열의 차이 함수, 정규화, 임계값, 보간 단계는 [공개 Yin.c](https://github.com/AudioKit/SoundpipeAudioKit/blob/5.7.4/Sources/Soundpipe/modules/custom/Yin.c)에서 확인했습니다. 이 구현은 내부에서 sample rate를 8로 나누는 전제가 있어 그대로 독립 추정기로 간주할 수 없습니다. [원저자 발표](https://www.auditory.org/postings/2002/26.html)는 YIN과 사용 조건이 따로 있는 MATLAB 배포물을 안내합니다. [원 논문 URL](http://audition.ens.fr/adc/pdf/2002_JASA_YIN.pdf)은 이번 조회에서 503/timeout으로 본문을 확인하지 못했습니다. 논문 자체의 성능 수치는 채택 근거에 사용하지 않았습니다.
- **수식에 따른 판단:** A4=440Hz, 평균율 기준 B0=30.8677Hz, C7=2093.0045Hz입니다. B0의 한 주기는 약 32.4ms이며 200ms에는 약 6.17주기만 들어옵니다. ±5센트는 주파수 비율 약 ±0.289%이고 B0에서는 약 ±0.089Hz입니다. 계산식은 `f = 440 × 2^((m−69)/12)`, 오차는 `1200 × log2(f측정/f기준)`입니다.
- **분석 창 후보에 대한 추론:** 48kHz에서 4096 표본은 85.3ms, B0 약 2.63주기입니다. 절반 길이까지만 지연을 탐색하는 YIN 구성에서도 B0 주기 약 1555표본을 포함할 수 있습니다. 이는 탐색 가능성일 뿐 충분한 신호나 정확도 증거가 아닙니다. C7 주기는 약 22.93표본이므로 정수 지연만으로 ±5센트를 기대하기 어렵고 보간 품질도 중요합니다. 단순 차이 함수는 계산량이 커질 수 있습니다.
- 베이스 앰프가 없는 조건에서는 마이크 위치, 약한 기본음, 배음, 어택과 주변 소음의 영향이 남습니다. 조사한 문서·테스트에는 이 조건의 iPhone B0 입력 자료가 없습니다. 알고리즘의 수학적 탐색 범위로 마이크 수음 성능까지 입증할 수 없습니다.
- [Apple measurement 모드](https://developer.apple.com/documentation/avfaudio/avaudiosession/mode-swift.struct/measurement)는 시스템 신호 처리를 줄이며 일부 dynamics 처리를 끕니다. 이것이 저음 수음이나 정확도를 보장하지는 않습니다. [Apple 하드웨어 설정 지침](https://developer.apple.com/library/archive/documentation/Audio/Conceptual/AudioSessionProgrammingGuide/OptimizingForDeviceHardware/OptimizingForDeviceHardware.html)은 preferred 값 설정 후 실제 sample rate와 IO buffer duration을 확인하도록 안내합니다.

## 피아노 기준음: AVAudioUnitSampler와 번들 음원 하나

**음원 후보: FreePats Upright Piano KW, small SF2, 배포 파일 날짜 2019-07-03.**

- [제작·배포 페이지](https://freepats.zenvoid.org/Piano/acoustic-grand-piano.html)는 녹음자 Gonzalo와 Roberto, 편집자 Roberto, 실제 Kawai 업라이트 피아노 녹음, 저음 루프, CC0 1.0을 명시합니다. 소형 SF2는 압축 5.8MiB, 괄호 표기 크기 10MiB입니다. [특정 배포 파일](https://freepats.zenvoid.org/Piano/UprightPianoKW/UprightPianoKW-small-SF2-20190703.7z)을 후보로 고정합니다. 페이지 상단의 2022-02-21과 소형 파일의 2019-07-03을 혼동하지 않습니다.
- [CC0 1.0 원문](https://creativecommons.org/publicdomain/zero/1.0/legalcode.en)은 권리 포기와 보충적 허가를 정합니다. 해당 배포 페이지의 명시와 연결하면 이 음원을 복사·수정하여 앱에 번들로 재배포할 근거가 명확합니다. 저작자 표시, 소스 공개, 동일조건변경허락 의무는 없습니다. 출처와 버전은 재현성을 위해 기록합니다.
- 배포 압축 파일은 설치·추출하지 않았습니다. 따라서 내부 라이선스 파일, SF2 preset 번호, 실제 keyRange 및 release generator 값은 확인하지 않았습니다. CC0 확인 근거는 위 제작·배포 페이지와 라이선스 원문입니다.
- [Apple loadSoundBankInstrument](https://developer.apple.com/documentation/avfaudio/avaudiounitsampler/loadsoundbankinstrument(at:program:bankmsb:banklsb:))는 SF2/DLS를 로컬 URL에서 읽습니다. 파일 읽기와 메모리 할당을 수행하므로 실시간 스레드에서 로드하지 말라고 명시합니다. 번들 SF2를 사전 로드하는 오프라인 구조의 근거입니다. `.7z` 자체를 sampler에 전달하는 구조는 아닙니다.
- C2~B6는 MIDI 36~95입니다. [startNote](https://developer.apple.com/documentation/avfaudio/avaudiounitmidiinstrument/startnote(_:withvelocity:onchannel:))와 [stopNote](https://developer.apple.com/documentation/avfaudio/avaudiounitmidiinstrument/stopnote(_:onchannel:))로 음별 MIDI 이벤트를 보내는 구성을 제안합니다. `stopNote`는 MIDI Note Off를 전송합니다. 동시 발음 수, voice stealing, 이 음원의 전 음역 재생은 아직 확인하지 않았습니다.
- 짧은 release는 noteOff 이후 음원의 envelope가 정합니다. [Apple TN2331](https://developer.apple.com/library/archive/technotes/tn2331/)은 AUSampler envelope의 Release Time과 time factor 제어를 설명합니다. 이를 근거로 SF2 envelope 또는 sampler 설정을 조절할 여지는 있으나, 임의의 SF2에서 고정 Swift 속성 하나로 원하는 release가 보장된다고 해석하지 않습니다. 최종 음원의 C2~B6, 여러 건반 동시 재생, 반복 noteOn/noteOff, noteOff 이후 잔향 시간은 미확인입니다. 요구의 ‘짧은’ release를 나타내는 수치도 아직 없습니다.

## 결정에 남은 사실

1. 지원할 iPhone에서 무앰프 베이스 B0 및 C7까지의 실제 입력 신호와 ±5센트 성공률.
2. 0.2초의 기준점: 발음 시작부터 최초 표시인지, 정확한 값의 안정화까지인지. 전체 지연 측정값은 없습니다.
3. PitchTap의 현재 버전에서 저음 회귀 재현 여부, 실제 sample rate 일치, main queue 부하 영향.
4. 선택한 AudioKit 조합의 Xcode 26·Swift 6 언어 모드 빌드와 해결된 의존성별 고지 목록.
5. Upright Piano KW 소형 SF2의 C2~B6 keyRange, preset, 다중발음 비용과 원하는 release 시간.

현재 근거는 네이티브 입력·직접 피치 추정과 Apple sampler를 우선 검토할 수 있는 수준입니다. 정확도·지연·음원 재생 품질의 달성 판정은 포함하지 않습니다.

## 결정 대화 중 정정

사용자가 저음 이슈의 해결 여부를 지적했습니다. 위 조사에 기록한 대로 수정 PR은 병합되었고 유지관리자는 수정 안내 후 이슈를 닫았습니다. 현재 PitchTap의 결함이 확인된 것으로 취급하여 직접 구현을 추천하는 근거로 사용하지 않습니다. 직접 구현의 조절 가능성은 유지되는 장점이지만, 앱 목표의 달성은 양쪽 모두 미검증이며 직접 구현은 구현·검증 비용이 추가됩니다. 구현량 감소를 선호하는 이번 앱에서는 AudioKit/SoundpipeAudioKit 우선 채택안을 다시 사용자에게 제시합니다. 이는 아직 합의되지 않은 수정 추천안입니다.

Apple sampler와 SF2의 사용 사례는 [AudioKit 샘플러 문서](https://www.audiokit.io/AudioKit/documentation/audiokit/samplers)와 [SoundFonts 앱](https://github.com/bradhowes/SoundFonts)에서 확인할 수 있습니다. Upright Piano KW라는 특정 음원까지 iOS의 보편적 선택이라는 근거는 확인하지 못했습니다.

## 채택 조건 확인

AudioKit은 AudioKit 커뮤니티가 운영하는 MIT 오픈소스 프로젝트입니다. Apple 공식 API와 운영 주체가 다릅니다. 2026-09-06 GitHub API에서 별 11,458개, 포크 1,621개를 확인했습니다. [저장소](https://github.com/AudioKit/AudioKit). 제작팀은 Synth One J6, Blackbox, Skoog 등 실제 사용 사례를 소개합니다. [사용 사례](https://audiokitpro.com/). 이 근거를 바탕으로 iOS 오디오 분야의 대표적 라이브러리라는 사용자 채택 조건에 부합한다고 판단했습니다. 시장 점유율이나 업계 표준 지위를 입증한 것은 아닙니다.

최종 선택과 버전 정책은 [Hibiki 기술 스택 결정](https://github.com/changyong-me/hibiki/issues/8)의 해결 댓글을 기준으로 합니다. 초기 직접 YIN 구현 추천은 최종 선택이 아닙니다.
