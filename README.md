<div align="center">

# PokétGym

**든 무게를 동물과 탈것 스티커로 돌려주는 웨이트 트레이닝 기록 앱**

운동을 기록하면 근육별 부하·회복·밸런스를 분석하고,
그날 든 무게를 *아프리카코끼리 1마리*, *토요타 랜드크루저 4대*처럼 스티커로 모아 줍니다.

![iOS](https://img.shields.io/badge/iOS-17%2B-black?logo=apple)
![Swift](https://img.shields.io/badge/Swift-SwiftUI-F05138?logo=swift&logoColor=white)
![SwiftData](https://img.shields.io/badge/SwiftData-local%20only-444)
![Tests](https://img.shields.io/badge/tests-238-2ea44f)
![Privacy](https://img.shields.io/badge/data-on%20device%20only-1f6feb)

<br>

<img src="docs/screenshots/home.jpg" width="19%" alt="홈">
<img src="docs/screenshots/routine.jpg" width="19%" alt="루틴">
<img src="docs/screenshots/insight-body.jpg" width="19%" alt="분석">
<img src="docs/screenshots/mypage.jpg" width="19%" alt="마이">
<img src="docs/screenshots/post-reveal.jpg" width="19%" alt="스티커 획득">

</div>

---

## 목차

1. [한눈에 보기](#한눈에-보기)
2. [화면 둘러보기](#화면-둘러보기)
3. [다른 앱과 무엇이 다른가](#다른-앱과-무엇이-다른가)
4. [기능 상세](#기능-상세)
5. [아키텍처와 흐름](#아키텍처와-흐름)
6. [개발 기간](#개발-기간)
7. [기술 스택](#기술-스택)
8. [실행하기](#실행하기)
9. [프로젝트 구조](#프로젝트-구조)
10. [테스트](#테스트)
11. [개인정보](#개인정보)
12. [화면 보면서 디자인 고치기](#화면-보면서-디자인-고치기)

---

## 한눈에 보기

| | |
|---|---|
| **한 줄 소개** | 운동 기록 + 근육 회복 분석 + 스티커 수집 |
| **플랫폼** | iPhone, iOS 17 이상, 세로 화면, 다크 전용 |
| **언어** | 한국어 UI, 무게 단위 kg / lb |
| **운동 라이브러리** | 1,324종목 (한글 이름 포함, 유산소 29종) |
| **스티커** | AI 실사 이미지 300종, 컬렉션 30개 |
| **프로그램** | 5×5, PHUL, PPL 등 36개 + 목표 기반 추천 |
| **데이터** | 모두 기기 안에만 저장. 서버·계정·광고 없음 |
| **코드 규모** | 앱 약 1만 8천 줄, 테스트 약 3천 줄 (Swift) |

---

## 화면 둘러보기

하단 바에 탭 4개(홈·루틴·분석·마이)가 있고, 오른쪽 둥근 ▶ 버튼이 어디서든 운동을 시작합니다. 아래 화면은 모두 시뮬레이터(iPhone 17 Pro)에서 데모 데이터(운동 40일치)로 찍었습니다.

### 🏠 홈 — 오늘 한 줄과 스티커 달력

<img src="docs/screenshots/home.jpg" width="24%" align="left" alt="홈">

- 오늘 상태를 한 줄로: 운동 완료 / 오늘 루틴과 시작 버튼 / 쉬는 날
- **스티커 달력**: 운동한 날마다 그날 가장 무거운 스티커가 붙습니다. 날짜를 누르면 그날 운동 기록, 메모, 수정, 공유가 열립니다.
- 이번 주 총 무게, 연속 운동 일수, 다음 스티커까지 남은 무게

<br clear="left">

### 📋 루틴 — 주간 플랜과 내 루틴

<table>
<tr>
<td align="center" width="25%"><img src="docs/screenshots/routine.jpg" alt="루틴 목록"><br><sub>루틴 목록</sub></td>
<td align="center" width="25%"><img src="docs/screenshots/routine-detail.jpg" alt="루틴 상세"><br><sub>루틴 상세 (타임라인)</sub></td>
<td align="center" width="25%"><img src="docs/screenshots/routine-plan.jpg" alt="플랜 방식"><br><sub>플랜 방식 (요일 고정 / 순환)</sub></td>
</tr>
</table>

- **주간 플랜**: 요일마다 루틴을 정하는 *요일 고정*, 쉬는 날 수를 두고 돌아가는 *순환* 두 가지
- **루틴 카드**: 앞·뒤 근육맨 그림으로 이 루틴이 쓰는 부위가 한눈에 보입니다.
- **루틴 상세**: 종목마다 카드 한 장. 카드를 누르면 세트·횟수를 휠로 바꾸고, 길게 눌러 끌면 순서가 바뀌고, 왼쪽으로 밀면 빼기(되돌리기 가능)
- **프로그램 찾기**: 36개 프로그램을 검색하고 루틴으로 가져옵니다. **운동 라이브러리** 검색창은 눌러서 바로 타이핑합니다.

### 📊 분석 — 오늘 / 훈련 / 몸

<table>
<tr>
<td align="center" width="25%"><img src="docs/screenshots/insight-today.jpg" alt="분석 오늘"><br><sub>Today · 준비도와 추천</sub></td>
<td align="center" width="25%"><img src="docs/screenshots/insight-training.jpg" alt="분석 훈련"><br><sub>Training · 볼륨과 1RM</sub></td>
<td align="center" width="25%"><img src="docs/screenshots/insight-body.jpg" alt="분석 몸"><br><sub>Body · 회복 지도</sub></td>
</tr>
</table>

- **Today**: 수면·안정 심박·HRV·근육 회복으로 계산한 *준비도 점수*와 오늘 추천 운동
- **Training**: 최근 7일 / 8주 볼륨, 주요 종목 추정 1RM, 밀기·당기기 / 상하체 밸런스
- **Body**: 근육 10곳의 피로·회복 중·회복됨을 큰 근육맨 하나에 표시(앞/뒤 전환), 체성분 추이, 컨디션

### 👤 마이 — 프로필, 등급, 도감

<table>
<tr>
<td align="center" width="20%"><img src="docs/screenshots/mypage.jpg" alt="마이"><br><sub>마이</sub></td>
<td align="center" width="20%"><img src="docs/screenshots/mypage-physical.jpg" alt="피지컬"><br><sub>피지컬 점수</sub></td>
<td align="center" width="20%"><img src="docs/screenshots/mypage-strength.jpg" alt="스트렝스"><br><sub>스트렝스 등급</sub></td>
<td align="center" width="20%"><img src="docs/screenshots/mypage-stickers.jpg" alt="도감"><br><sub>스티커 도감</sub></td>
<td align="center" width="20%"><img src="docs/screenshots/mypage-collection.jpg" alt="컬렉션"><br><sub>컬렉션 (초원과 거구)</sub></td>
</tr>
</table>

- **피지컬 점수**: 체지방률 점수와 근육(FFMI) 점수의 평균으로 아이언 ~ 레전드 9단계 메달
- **스트렝스**: 추정 1RM ÷ 체중을 종목 기준과 비교해 입문 ~ 엘리트 5단계, 원판 메달
- **도감**: 300종 중 얻은 스티커만 색이 나오고 나머지는 실루엣. 컬렉션 30개를 채우는 재미

### 🏋️ 운동하기 — 시작, 기록, 결과

<table>
<tr>
<td align="center" width="25%"><img src="docs/screenshots/workout-start.jpg" alt="운동 시작"><br><sub>① 시작 (오늘 루틴 추천)</sub></td>
<td align="center" width="25%"><img src="docs/screenshots/workout-active.jpg" alt="운동 중"><br><sub>② 운동 중</sub></td>
<td align="center" width="25%"><img src="docs/screenshots/post-reveal.jpg" alt="스티커 획득"><br><sub>③ 스티커 획득</sub></td>
<td align="center" width="25%"><img src="docs/screenshots/post-result.jpg" alt="결과"><br><sub>④ 결과와 새 기록</sub></td>
</tr>
</table>

### 📤 공유 카드 — 내 사진이 주인공

<table>
<tr>
<td align="center" width="20%"><img src="docs/screenshots/share-elephant.jpg" alt="코끼리"><br><sub>코끼리</sub></td>
<td align="center" width="20%"><img src="docs/screenshots/share-sign.jpg" alt="사인"><br><sub>사인</sub></td>
<td align="center" width="20%"><img src="docs/screenshots/share-receipt.jpg" alt="영수증"><br><sub>영수증</sub></td>
<td align="center" width="20%"><img src="docs/screenshots/share-polaroid.jpg" alt="폴라로이드"><br><sub>폴라로이드</sub></td>
<td align="center" width="20%"><img src="docs/screenshots/share-record.jpg" alt="기록"><br><sub>기록</sub></td>
</tr>
</table>

### 🚀 처음 실행 안내

<table>
<tr>
<td align="center" width="25%"><img src="docs/screenshots/onboarding-0.jpg" alt="소개 1"><br><sub>스티커 보상</sub></td>
<td align="center" width="25%"><img src="docs/screenshots/onboarding-1.jpg" alt="소개 2"><br><sub>근육 회복 지도</sub></td>
<td align="center" width="25%"><img src="docs/screenshots/onboarding-2.jpg" alt="소개 3"><br><sub>할 수 있는 것</sub></td>
<td align="center" width="25%"><img src="docs/screenshots/onboarding-3.jpg" alt="목표"><br><sub>목표 고르기</sub></td>
</tr>
</table>

### ⚙️ 설정

<img src="docs/screenshots/mypage-settings.jpg" width="24%" align="left" alt="설정">

단위(kg/lb), 기본 휴식 시간, 운동 알림, 건강 앱 연결, 백업 파일 내보내기·복원, 세트 CSV 내보내기, 개인정보 처리방침, 모든 데이터 지우기

<br clear="left">

---

## 다른 앱과 무엇이 다른가

일반 운동 기록 앱은 숫자 표와 그래프가 전부라서 "기록은 하는데 다시 열 이유"가 약합니다. PokétGym은 같은 기록을 세 가지 다른 방식으로 되돌려 줍니다.

| | 일반 운동 기록 앱 | PokétGym |
|---|---|---|
| **보상** | 숫자 기록, 배지 | 든 무게에 맞는 **동물·탈것 스티커 300종**. 정확한 모델명과 무게 표기, 도감을 채우는 수집 요소 |
| **분석 표현** | 부위별 막대 그래프 | **앞·뒤 근육맨**에 부하·회복을 색으로 칠해 *어디가 지쳤는지* 바로 보임 |
| **무게 감각** | "4,500kg" | "**아프리카코끼리 1마리만큼 들었어요**" 처럼 배수로 말해 줌 |
| **다음 무게** | 직접 정함 | 직전 기록과 RPE로 **다음 무게 제안** |
| **회복** | 거의 없음 | 근육별 피로·회복 중·회복됨, 수면·HRV를 합친 **준비도 점수** |
| **등급** | 없음 | 체성분 기반 **피지컬 점수**와 1RM÷체중 기반 **스트렝스 등급** |
| **공유** | 숫자 캡처 | **내 사진이 주인공**인 카드 5종, 드래그로 맞추고 기울기도 자동 보정 |
| **데이터** | 계정과 클라우드 | **전부 기기 안**. 서버·계정·광고 없음, 백업 파일로 직접 옮김 |

**설계 원칙**
- 숫자는 크게, 글은 적게. 색은 흑백 한 가지 테마 하나만 쓰고, 근육의 빨강만 눈에 띄게 둡니다.
- 입력은 한 손으로. 큰 숫자 입력, 휠, 길게 눌러 끌기, 스와이프로 끝냅니다.
- 모든 분석 화면에 "추정치이며 의학적 조언이 아님"을 표시합니다.

---

## 기능 상세

### 운동 기록
- 빈 운동 또는 **루틴으로 시작**, 세트마다 무게·반복·RPE·워밍업 표시
- 진행 중인 운동은 앱을 꺼도 유지됩니다. 바꿔 둔 무게, 휴식 타이머, 일시정지까지 남습니다(`WorkoutDraft`).
- 세트 번호를 누르면 **1 → W(워밍업) → D(드롭 세트)** 순으로 바뀝니다. 드롭 세트 앞에서는 휴식 타이머가 돌지 않습니다.
- **슈퍼세트**: 두 종목을 번갈아 한 세트씩 하고, 둘 다 끝나면 휴식
- **유산소**: 런·바이크·줄넘기 등은 시간(분)과 거리(km)로 기록
- 종목별 **최고 무게·추정 1RM·볼륨 추이** 그래프
- 휴식 타이머는 **잠금 화면 라이브 액티비티**에도 표시, 끝나면 소리·진동
- 지난 운동 수정, 기록하지 못한 날 나중에 추가(분석에는 반영, 스티커는 없음)
- 직접 만든 종목 추가(이름·주 부위·장비)

### 루틴과 프로그램
- **요일 고정 / 순환** 두 가지 주간 플랜, 순환은 루틴마다 쉬는 날 수 지정
- **프로그램 찾기**: 인기 / 스트렝스 / 근비대 / 홈트 / 초보자 맞춤 36개. "바꾸기"(전체 교체 + 계획)와 "추가"
- **규칙 기반 추천**: 요일 수와 경험이 분할을, 목표가 세트·횟수를 정하고 체중 기준 시작 무게까지 채움(`ProgramRecommender`)
- 루틴 상세는 타임라인 한 화면, 제목을 눌러 이름 바로 변경, 휴지통으로 즉시 삭제(되돌리기 5초)

### 근육 분석
- 근육 10개(가슴·등·어깨·이두·삼두·복근·둔근·대퇴사두·햄스트링·종아리)
- **부하 = 운동별 근육 기여도 × (무게 × 반복)**. 앞·뒤 근육맨 이미지에 부위 마스크를 곱하기로 칠하며, 홈·루틴·분석이 같은 컴포넌트(`MuscleFigure`)를 씁니다.
- 회복 추정(`RecoveryEstimator`), 밸런스(`MuscleBalance`), 준비도(`ReadinessScore`), 컨디션 분석(`ConditionAnalysis`)

### 스티커
- 300종: 동물·공룡·고대 생물 130, 탈것·군용·선박·열차 140, 실제 운석 20, 우주 정거장·탐사선 10
- 무게 구간은 네 갈래에서 받습니다.

| 갈래 | 비교하는 무게 | 구간 |
|---|---|---|
| 한 번에 든 무게 | 그날 가장 무거운 세트 | 200kg 이하 |
| 운동 1회 | 그날 총 무게 | 200kg 초과 ~ 1만 kg 미만 |
| 주간 누적 | 이번 주(월~일) 총 무게 | 1만 ~ 10만 kg 미만 |
| 평생 누적 | 지금까지 든 총 무게 | 10만 kg 이상 |

- 도달한 구간에서 **아직 없는 스티커를 무작위로** 줍니다. 다 모으면 가장 높은 구간에서 중복.

### 피지컬과 스트렝스
- 체성분은 **직접 입력, 결과지 사진 스캔(기기 안 글자 인식), 건강 앱**에서 받습니다.
- 모든 계산은 기기 안에서 합니다.

### 공유 카드
- 5종(코끼리·사인·영수증·폴라로이드·기록). 모든 카드에 **내 사진**을 넣고, 끌면 안내선에 붙고 기울기는 자동으로 수평을 맞춥니다. 무게 숨기기 토글

### 위젯과 알림
- 홈 화면 위젯 **이번 주 운동**(작게·중간·잠금 화면 2종): 주간 총 무게, 요일별 운동 여부, 연속 일수
- 운동 알림은 앞으로 14일치를 하루씩 예약하고, 이미 운동한 날은 보내지 않습니다.
- 체성분 4주 측정 알림

### 백업과 단위
백업 파일 내보내기·복원(복원은 없는 기록만 추가), 세트 CSV 내보내기, kg/lb 전환

> 더 자세한 동작은 [docs/APP_OVERVIEW.md](docs/APP_OVERVIEW.md)에 있습니다.

---

## 아키텍처와 흐름

화면(SwiftUI)은 하나의 상태 객체 `WorkoutStore`만 보고, 계산은 상태가 없는 순수 함수로 분리했습니다. 저장은 프로토콜 뒤에 숨겨서 테스트에서는 메모리로 바꿔 끼웁니다.

```mermaid
flowchart TB
    subgraph UI["Features (SwiftUI 화면)"]
        Home[Home]:::ui
        Routine[Routine]:::ui
        Insights[Insights]:::ui
        MyPage[MyPage]:::ui
        Workout[Workout]:::ui
        Share[Share]:::ui
    end

    DS["DesignSystem<br/>Theme · Typography · MuscleFigure"]:::ds

    subgraph State["상태"]
        Store["WorkoutStore<br/>@Observable"]:::core
        Nav["AppNavigator"]:::core
    end

    subgraph Pure["Core/Analytics (순수 계산)"]
        Load[MuscleLoad]:::calc
        Rec[Recovery · Readiness]:::calc
        Prog[ProgressionAdvisor]:::calc
        Stk[StickerBook]:::calc
        Lvl[Strength · Physical]:::calc
    end

    subgraph Data["데이터"]
        Repo["WorkoutRepository<br/>(protocol)"]:::core
        SD[("SwiftData")]:::store
        JSON[("exercises.json<br/>스티커 · 프로그램")]:::store
    end

    Ext["Health · 결과지 스캔<br/>위젯 · 라이브 액티비티"]:::ext

    UI --> Store
    UI --> DS
    UI --> Nav
    Store --> Pure
    Store --> Repo
    Repo --> SD
    Store --> JSON
    Ext <--> Store

    classDef ui fill:#2b2b2e,stroke:#888,color:#fff
    classDef ds fill:#3a2a2a,stroke:#c53a2b,color:#fff
    classDef core fill:#1f3a5f,stroke:#6aa9ff,color:#fff
    classDef calc fill:#24402e,stroke:#5cc286,color:#fff
    classDef store fill:#4a3b1a,stroke:#e3a443,color:#fff
    classDef ext fill:#333,stroke:#aaa,color:#fff,stroke-dasharray: 4 3
```

### 운동 한 번의 흐름

```mermaid
sequenceDiagram
    actor U as 사용자
    participant V as 화면(Workout)
    participant S as WorkoutStore
    participant A as Analytics
    participant R as Repository(SwiftData)

    U->>V: 루틴 선택, 운동 시작
    V->>S: startWorkout(from:)
    S->>R: 진행 중 운동 저장(앱을 꺼도 유지)
    loop 세트마다
        U->>V: 무게·반복·RPE 입력
        V->>S: addSet(...)
        S->>A: 다음 무게 제안(ProgressionAdvisor)
    end
    U->>V: 운동 마치기
    V->>S: finishWorkout()
    S->>R: 세션 저장
    S->>A: 근육 부하·PR·스티커 구간 계산
    A-->>S: 부하, 새 기록, 받을 스티커
    S-->>V: 설문 → 스티커 뽑기 → 결과
    V-->>U: 공유 카드 만들기
```

### 설계 결정

| 결정 | 이유 |
|---|---|
| **순수 계산 분리** (`Core/Analytics`) | 부하·회복·스티커 규칙을 UI 없이 단위 테스트하고 위젯과 공유하려고 |
| **저장소 프로토콜** | 테스트는 메모리, 앱은 SwiftData. 저장 방식을 바꿔도 화면은 그대로 |
| **번들 데이터 + JSON** | 운동 1,324종과 스티커 300종 목록은 코드가 아니라 데이터로 관리 |
| **근육맨은 마스크 곱하기** | 이미지 하나에 부위 마스크만 바꿔 칠하므로 색 규칙을 한 곳에서 관리 |
| **서버 없음** | 개인 운동·몸 데이터를 밖으로 보내지 않기 위해. 백업은 사용자가 직접 파일로 |
| **UI 테스트 + 시뮬레이터 캡처 스크립트** | 화면을 눈으로 확인하는 개발 흐름을 반복 가능하게 |

---

## 개발 기간

**2026년 10월 4일 ~ 11월 1일 (약 4주, 커밋 61개)**

```mermaid
gantt
    title 개발 흐름
    dateFormat YYYY-MM-DD
    axisFormat %m/%d
    section 기반
    모델·부하 계산·기본 화면·저장소        :2026-10-04, 2d
    section 기능
    회복 지도·날짜 시트·다음 무게 제안      :2026-10-21, 3d
    근육맨 3D 포즈, 훈련 탭 개편           :2026-10-24, 3d
    스티커 300종 (실사 이미지 제작)        :2026-10-26, 1d
    section 출시 준비
    감사 수정·온보딩·위젯·프로그램 36개     :2026-10-27, 5d
    section 다듬기
    공유 카드 v2·루틴 타임라인             :2026-10-31, 2d
```

| 시기 | 한 일 |
|---|---|
| 10/04 | 기반: 운동·세트·루틴 모델, 부하 계산, 최소 화면, 저장소 |
| 10/21 ~ 10/24 | 회복 지도, 날짜 시트, 눈금자 입력, 다음 무게 제안, 스티커 뽑기 화면 |
| 10/25 ~ 10/26 | 근육맨 3D 포즈, 분석 훈련 탭 개편, **스티커 300종**, 영양 기능 제거 |
| 10/27 ~ 10/30 | 감사 항목 수정, 운동 상태 복원, 직접 만든 종목, 위젯, 드롭 세트·슈퍼세트·유산소, 프로그램 |
| 10/31 ~ 11/01 | 처음 실행 안내 개편, 프로그램 36개, 공유 카드 v2, 루틴 상세 타임라인 |

---

## 기술 스택

| 영역 | 사용 |
|---|---|
| UI | SwiftUI (iOS 17+), Swift Charts, `@Observable` |
| 저장 | SwiftData + `WorkoutRepository` 프로토콜, UserDefaults(계획·설정) |
| 시스템 연동 | HealthKit(수면·심박·HRV·체성분), Vision 글자 인식 + VisionKit 문서 스캔, WidgetKit, ActivityKit(라이브 액티비티), 로컬 알림, App Group |
| 프로젝트 | XcodeGen(`project.yml`), XCTest / XCUITest |
| 글꼴 | Titan One(숫자·제목), Kaushan Script(로고·한 단어 보상), 본문은 시스템 글꼴 (모두 SIL OFL) |
| 이미지 | 스티커·근육맨·메달 직접 제작(Higgsfield 등으로 생성 후 후처리) |

---

## 실행하기

필요한 것: Xcode 26, [XcodeGen](https://github.com/yonaskolb/XcodeGen)

```sh
brew install xcodegen
xcodegen generate          # project.yml에서 PoketGym.xcodeproj 생성
open PoketGym.xcodeproj    # 실행 대상을 iPhone 시뮬레이터로 고르고 ⌘R
```

### iPhone에 설치

1. iPhone을 Mac에 연결하고 잠금을 풉니다. 처음이면 설정 > 개인정보 보호 및 보안 > 개발자 모드를 켜고 재시동합니다.
2. `xcodegen generate && open PoketGym.xcodeproj`
3. 실행 대상을 연결한 iPhone으로 고르고, Product > Scheme > Edit Scheme > Run > Build Configuration을 **Release**로 바꾼 뒤 ⌘R
4. "신뢰하지 않는 개발자"가 뜨면 설정 > 일반 > VPN 및 기기 관리에서 신뢰합니다.

서명 팀은 `project.yml`의 `DEVELOPMENT_TEAM`을 **본인 팀으로 바꿔 주세요.** 무료 개인 팀으로 설치한 앱은 7일 뒤 실행되지 않으니 그때 다시 ⌘R로 설치합니다(기록은 남습니다). App Store와 TestFlight에는 Apple Developer Program 가입이 필요합니다.

---

## 프로젝트 구조

```
PoketGym/
  App/            앱 진입점, 탭 바, 내비게이터
  DesignSystem/   색(Theme), 글꼴(Typography), 공통 컴포넌트, 근육 지도(MuscleFigure)
  Core/
    Models/       운동, 세트, 세션, 루틴, 스티커, 체성분 같은 값 타입
    Data/         번들 데이터: 운동 라이브러리, 스티커 300종, 컬렉션 30개, 프로그램 36개, 데모
    Analytics/    계산만 하는 코드: 부하, 회복, 밸런스, 기록, 스트렝스, 피지컬, 스티커, 추천
    Store/        WorkoutStore: 화면이 쓰는 상태와 동작을 한곳에
    Persistence/  저장소 프로토콜과 SwiftData 구현
  Features/       Home, Workout, Routine, Insights, MyPage, Onboarding, Profile, Share, Shared
  Health/         건강 앱 읽기, 결과지 스캔과 글자 인식, 측정 알림
  Resources/      Assets(스티커, 원판, 근육 지도, 메달), exercises.json
Widgets/, Shared/ 홈 화면 위젯, 라이브 액티비티, 공유 타입
Tests/            단위 테스트
UITests/          UI 테스트
docs/             앱 설명서, 개인정보 처리방침, README용 스크린샷
scripts/          시뮬레이터 화면 캡처 스크립트
PoketGym_Asset/   이미지 원본과 생성물 (앱에는 들어가지 않음)
```

---

## 테스트

```sh
xcodebuild test -project PoketGym.xcodeproj -scheme PoketGym \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro'
```

- **단위 테스트**: 부하·회복·스티커 구간·스트렝스·피지컬·추천·저장소·검색 등 계산 규칙
- **UI 테스트**: 처음 실행 안내, 운동 시작부터 결과까지, 루틴 순서 바꾸기·스와이프 삭제·세트 수정·이름 변경, 프로그램 찾기, 공유 카드 편집
- 총 238개 중 233개 통과. 실패 4개는 날짜(월초에 "3일 전"이 지난달) 가정과 시뮬레이터 스와이프 시간 초과로 알려져 있고, 정리할 예정입니다.

---

## 개인정보

모든 데이터는 기기 안에만 있고 서버로 보내지 않습니다. 건강 앱 데이터는 앱 안에서 계산에만 쓰입니다. 설정 > 개인정보 처리방침과 [docs/PRIVACY.md](docs/PRIVACY.md), 설정 > 모든 데이터 지우기, 개인정보 매니페스트(`Resources/PrivacyInfo.xcprivacy`)를 확인하세요.

---

## 화면 보면서 디자인 고치기

시뮬레이터에 데모 데이터를 넣고 화면을 캡처합니다. 결과는 `build/shots/`에 저장됩니다. (이 README의 화면도 이 스크립트로 찍었습니다.)

```sh
scripts/shot.sh home TAB=home                          # 홈
scripts/shot.sh routine TAB=routine PUSH=routine       # 루틴 상세
scripts/shot.sh insight TAB=insight PAGE=training      # 분석 (PAGE=today|training|body)
scripts/shot.sh workout SCREEN=workout                 # 운동 중 (SCREEN=start|workout|post)
scripts/shot.sh result SCREEN=post STAGE=result        # 운동 직후 (STAGE=reveal|result)
scripts/shot.sh card SCREEN=share TEMPLATE=영수증      # 공유 카드
scripts/shot.sh stickers TAB=mypage PUSH=stickers      # 마이 안쪽 (settings,physical,strength,stickers,collection:giants)
scripts/shot.sh first DEMO=empty ONBOARDING=1 ONBOARDING_STEP=2   # 처음 실행 안내 (0~3)
```

| 화면 | 파일 |
|---|---|
| 홈, 달력, 날짜 상세 | `Features/Home/HomeView.swift`, `StickerCalendar.swift` |
| 운동 시작, 운동 중 | `Features/Workout/StartSheet.swift`, `ActiveWorkoutView.swift` |
| 설문, 스티커 획득, 결과 | `Features/Workout/PostWorkoutView.swift` |
| 루틴 목록, 상세 | `Features/Routine/RoutineListView.swift`, `RoutineDetailView.swift` |
| 분석 | `Features/Insights/InsightsView.swift` |
| 마이, 설정, 도감 | `Features/MyPage/` |
| 색, 글꼴, 크기 | `DesignSystem/Theme.swift`, `Typography.swift` |

---

<div align="center">

PokétGym · 앱에 보이는 이름은 **PokétGym**, 코드와 번들 ID는 **PoketGym**

</div>
