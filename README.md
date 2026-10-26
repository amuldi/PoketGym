# PokétGym

웨이트 트레이닝 기록을 근육별 분석과 스티커 수집으로 바꿔 주는 iPhone 앱입니다. 앱에 보이는 이름은 **PokétGym**이고, 코드와 폴더, 번들 ID에서는 é 없이 **PoketGym**을 씁니다.

## 실행

```sh
xcodegen generate          # project.yml에서 PoketGym.xcodeproj 생성
open PoketGym.xcodeproj
```

테스트:

```sh
xcodebuild test -project PoketGym.xcodeproj -scheme PoketGym \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro'
```

## 구조

```
PoketGym/
  App/            앱 진입점, 탭 바, 앱 이름
  DesignSystem/   테마(Theme), 글꼴(Typography), 공통 컴포넌트, 근육 지도(MuscleFigure), 물결 막대(Wave)
  Core/
    Models/       운동, 세트, 세션, 루틴, 스티커, 컬렉션, 체성분 같은 값 타입
    Data/         번들 데이터: 운동 라이브러리, 스티커 300종, 컬렉션 30개, 시작용 샘플
    Analytics/    계산만 하는 코드: 근육 부하, 회복, 밸런스, 기록, 스트렝스, 피지컬 점수, 스티커
    Store/        WorkoutStore: 화면이 쓰는 상태와 동작을 한곳에
    Persistence/  저장소 프로토콜과 SwiftData 구현
  Features/       화면별 SwiftUI 뷰 (Home, Workout, Routine, Insights, MyPage, Shared)
  Health/         건강 앱 읽기, 결과지 스캔과 글자 인식
  Resources/      Assets(스티커, 원판, 근육 지도, 근육맨 포즈, 메달), exercises.json
Tests/            단위 테스트
UITests/          UI 테스트
docs/             앱 설명서
scripts/          시뮬레이터 화면 캡처 스크립트
Widgets/, Shared/ 잠금 화면 위젯(휴식 타이머)과 공유 타입
PoketGym_Asset/   이미지 원본과 생성물 (앱에는 들어가지 않음)
```

## 화면 보면서 디자인 고치기

시뮬레이터에 데모 데이터(운동 40일치, 스티커, 체성분)를 넣고 화면을 캡처합니다. 결과는 `build/shots/`에 저장됩니다.

```sh
scripts/shot.sh home TAB=home                          # 홈
scripts/shot.sh insight TAB=insight PAGE=training      # 분석 훈련 (PAGE=today|training|body)
scripts/shot.sh theme TAB=home THEME=COBALT            # 다른 테마로
scripts/shot.sh workout SCREEN=workout                 # 운동 중 (SCREEN=start|workout|post)
scripts/shot.sh result SCREEN=post STAGE=result        # 운동 직후 (STAGE=reveal|result)
scripts/shot.sh card SCREEN=share TEMPLATE=영수증 PHOTO=/path/a.jpg   # 공유 카드 (SCREEN=share|sharesummary)
scripts/shot.sh stickers TAB=mypage PUSH=stickers      # 마이 안쪽 (PUSH=settings,physical,strength,stickers,collection:giants)
```

고치고 싶은 화면을 말하면 해당 파일을 수정하고 같은 명령으로 다시 캡처해 비교합니다. 화면별 파일은 아래와 같습니다.

| 화면 | 파일 |
|---|---|
| 홈, 달력, 날짜 상세 | `Features/Home/HomeView.swift`, `StickerCalendar.swift` |
| 운동 시작 시트 | `Features/Workout/StartSheet.swift` |
| 운동 중, 휴식 바 | `Features/Workout/ActiveWorkoutView.swift` |
| 설문, 스티커 획득, 결과 | `Features/Workout/PostWorkoutView.swift` |
| 루틴 목록, 상세, 새 루틴 | `Features/Routine/RoutineListView.swift` |
| 분석 오늘, 훈련, 몸 | `Features/Insights/InsightsView.swift` |
| 마이, 설정 | `Features/MyPage/MyPageView.swift`, `SettingsView.swift` |
| 피지컬, 스트렝스, 도감 | `Features/MyPage/` 안의 같은 이름 파일 |
| 색, 글꼴, 크기 | `DesignSystem/Theme.swift`, `Typography.swift` |

## 규칙

- 계산은 `Core/Analytics`에, 화면 상태는 `WorkoutStore`에, 뷰는 그리기만 합니다.
- 저장은 `WorkoutRepository`를 거칩니다. 저장소 없이 만든 `WorkoutStore`는 메모리에만 있어 테스트와 미리보기에 씁니다.
- 화면 문구에 가운뎃점과 느낌표를 쓰지 않습니다.
