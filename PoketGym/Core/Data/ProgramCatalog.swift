import Foundation

/// Ready-made programs for the program finder. Built from common, widely used training structures
/// (full body, upper/lower, push/pull/legs, body-part splits, 5×5-style strength work). Every
/// exercise id is in the bundled library (checked by a test).
enum ProgramCatalog {
    typealias Day = TrainingProgram.Day

    static func program(id: String) -> TrainingProgram? { all.first { $0.id == id } }

    static var popular: [TrainingProgram] { all.filter(\.isPopular) }

    static func programs(in category: TrainingProgram.Category) -> [TrainingProgram] {
        all.filter { $0.category == category }
    }

    private static func d(_ name: String, _ items: [(String, Int, Int)]) -> Day {
        Day(name: name, items: items.map { Day.Item(exerciseID: $0.0, sets: $0.1, reps: $0.2) })
    }

    private static let mwf = [2, 4, 6]
    private static let fourDays = [2, 3, 5, 6]
    private static let weekdaysOnly = [2, 3, 4, 5, 6]
    private static let sixDays = [2, 3, 4, 5, 6, 7]

    static let all: [TrainingProgram] = strength + muscle + home + beginner

    // MARK: - 스트렝스

    static let strength: [TrainingProgram] = [
        TrainingProgram(
            id: "strength-5x5", name: "5×5 스트렝스", summary: "큰 운동 3개를 5회 5세트. 다 채우면 다음에 무게를 올려요",
            category: .strength, isPopular: true, split: 1, schedule: .rotation(rest: [1, 1]),
            days: [d("5×5 A", [("squat", 5, 5), ("bench_press", 5, 5), ("ds_0027", 5, 5)]),
                   d("5×5 B", [("squat", 5, 5), ("ds_0091", 5, 5), ("ds_0032", 1, 5)])],
            keywords: ["근력", "바벨", "5x5", "a/b"]),
        TrainingProgram(
            id: "strength-3x5", name: "3×5 기초 근력", summary: "매번 스쿼트, 번갈아 벤치·프레스. 짧고 무겁게",
            category: .strength, split: 1, schedule: .rotation(rest: [1, 1]),
            days: [d("3×5 A", [("squat", 3, 5), ("bench_press", 3, 5), ("ds_0032", 1, 5)]),
                   d("3×5 B", [("squat", 3, 5), ("ds_0091", 3, 5), ("ds_0648", 5, 3)])],
            keywords: ["근력", "바벨", "3x5", "파워 클린"]),
        TrainingProgram(
            id: "strength-powerbuilding", name: "파워빌딩 4일", summary: "상체·하체를 힘 하루, 크기 하루씩. 근력과 근육을 같이",
            category: .strength, isPopular: true, split: 2, schedule: .weekdays(fourDays),
            days: [d("상체 힘", [("bench_press", 4, 5), ("ds_0027", 4, 5), ("ds_0091", 3, 8), ("pull_up", 3, 6), ("biceps_curl", 3, 8), ("triceps_pushdown", 3, 8)]),
                   d("하체 힘", [("squat", 4, 5), ("ds_0032", 3, 5), ("leg_press", 3, 10), ("leg_curl", 3, 8), ("calf_raise", 4, 8)]),
                   d("상체 크기", [("ds_0314", 4, 10), ("chest_fly", 3, 12), ("seated_row", 4, 12), ("lat_pulldown", 4, 12), ("lateral_raise", 3, 15), ("biceps_curl", 3, 12), ("triceps_pushdown", 3, 12)]),
                   d("하체 크기", [("ds_0042", 4, 10), ("ds_0336", 3, 12), ("ds_0585", 4, 12), ("leg_curl", 4, 12), ("calf_raise", 4, 15)])],
            keywords: ["근력", "근비대", "상하체", "파워"]),
        TrainingProgram(
            id: "strength-big3", name: "3대 운동 주 3일", summary: "하루 하나씩 스쿼트·벤치·데드를 무겁게, 나머지는 보조로",
            category: .strength, split: 1, schedule: .weekdays(mwf),
            days: [d("스쿼트 데이", [("squat", 5, 3), ("bench_press", 3, 8), ("romanian_deadlift", 3, 8), ("ds_0872", 3, 15)]),
                   d("벤치 데이", [("bench_press", 5, 3), ("squat", 3, 8), ("ds_0027", 4, 8), ("ds_0030", 3, 8)]),
                   d("데드 데이", [("ds_0032", 5, 3), ("ds_0091", 4, 6), ("pull_up", 3, 8), ("ds_0042", 3, 6)])],
            keywords: ["3대", "스쿼트", "벤치", "데드리프트", "근력"]),
        TrainingProgram(
            id: "strength-upper-lower", name: "상하체 근력 4일", summary: "벤치·프레스, 스쿼트·데드를 하루씩 주인공으로",
            category: .strength, split: 2, schedule: .weekdays(fourDays),
            days: [d("상체 A · 벤치", [("bench_press", 5, 5), ("ds_0027", 5, 5), ("ds_0091", 3, 8), ("ds_1326", 3, 8)]),
                   d("하체 A · 스쿼트", [("squat", 5, 5), ("romanian_deadlift", 3, 8), ("leg_press", 3, 10), ("calf_raise", 3, 12)]),
                   d("상체 B · 프레스", [("ds_0091", 5, 5), ("pull_up", 5, 5), ("incline_bench_press", 3, 8), ("seated_row", 3, 10)]),
                   d("하체 B · 데드", [("ds_0032", 5, 3), ("ds_0042", 3, 6), ("leg_curl", 3, 10), ("ds_0472", 3, 10)])],
            keywords: ["근력", "상하체", "바벨"]),
        TrainingProgram(
            id: "strength-bench", name: "벤치프레스 집중 4일", summary: "벤치를 주 2번, 무거운 날과 반복 많은 날로 나눠요",
            category: .strength, split: 4, schedule: .weekdays(fourDays),
            days: [d("벤치 무겁게", [("bench_press", 5, 3), ("ds_0030", 3, 6), ("ds_0027", 4, 6), ("ds_0061", 3, 10)]),
                   d("하체", [("squat", 4, 5), ("romanian_deadlift", 3, 8), ("leg_press", 3, 10), ("calf_raise", 3, 12)]),
                   d("벤치 볼륨", [("bench_press", 4, 8), ("ds_0314", 3, 10), ("chest_fly", 3, 12), ("lateral_raise", 3, 15), ("triceps_pushdown", 3, 12)]),
                   d("등과 이두", [("pull_up", 4, 6), ("ds_0027", 3, 8), ("lat_pulldown", 3, 10), ("ds_0031", 3, 10)])],
            keywords: ["벤치", "가슴", "근력"]),
        TrainingProgram(
            id: "strength-squat", name: "스쿼트 집중 3일", summary: "스쿼트를 매번, 무겁게·가볍게·중간으로 강도를 바꿔요",
            category: .strength, split: 1, schedule: .weekdays(mwf),
            days: [d("무거운 날", [("squat", 5, 5), ("bench_press", 4, 6), ("ds_0027", 4, 6)]),
                   d("가벼운 날", [("ds_0042", 3, 8), ("ds_0091", 4, 6), ("ds_1326", 3, 8), ("ds_0044", 3, 10)]),
                   d("중간 날", [("squat", 4, 3), ("ds_0032", 3, 3), ("ds_0251", 3, 10)])],
            keywords: ["스쿼트", "하체", "근력"]),
        TrainingProgram(
            id: "strength-powerlifting", name: "파워리프팅 입문 4일", summary: "3대 운동을 하루씩 + 벤치 보조. 기록 올리기용",
            category: .strength, split: 4, schedule: .weekdays(fourDays),
            days: [d("스쿼트", [("squat", 4, 5), ("leg_press", 3, 8), ("leg_curl", 3, 10), ("ds_0872", 3, 15)]),
                   d("벤치", [("bench_press", 4, 5), ("ds_0314", 3, 8), ("ds_0061", 3, 10), ("lateral_raise", 3, 15)]),
                   d("데드리프트", [("ds_0032", 3, 5), ("ds_0027", 4, 8), ("pull_up", 3, 8), ("ds_0489", 3, 12)]),
                   d("벤치 보조", [("ds_0030", 4, 6), ("ds_0091", 3, 8), ("seated_row", 3, 10), ("triceps_pushdown", 3, 12)])],
            keywords: ["파워리프팅", "3대", "근력", "기록"]),
    ]

    // MARK: - 근비대

    static let muscle: [TrainingProgram] = [
        TrainingProgram(
            id: "muscle-ppl6", name: "PPL 6일", summary: "밀기·당기기·하체를 주 2번씩. 날마다 집중 부위가 달라요",
            category: .muscle, isPopular: true, split: 3, schedule: .weekdays(sixDays),
            days: [d("밀기 · 가슴", [("bench_press", 4, 6), ("shoulder_press", 3, 10), ("ds_0251", 3, 12), ("ds_0061", 3, 10), ("lateral_raise", 3, 15)]),
                   d("당기기 · 광배", [("pull_up", 4, 6), ("seated_row", 3, 12), ("lat_pulldown", 3, 12), ("ds_0313", 3, 10), ("ds_0318", 3, 12)]),
                   d("하체 · 앞쪽", [("squat", 4, 6), ("romanian_deadlift", 3, 10), ("leg_press", 3, 15), ("ds_0585", 3, 12), ("calf_raise", 3, 12)]),
                   d("밀기 · 어깨", [("ds_0091", 4, 5), ("ds_0030", 3, 10), ("ds_0227", 3, 12), ("ds_0194", 3, 12), ("lateral_raise", 3, 20)]),
                   d("당기기 · 등 두께", [("ds_0027", 4, 8), ("ds_1323", 3, 12), ("ds_0383", 3, 15), ("ds_0406", 3, 12), ("ds_0447", 3, 12)]),
                   d("하체 · 뒤쪽", [("ds_0032", 3, 3), ("ds_0046", 3, 10), ("hip_thrust", 3, 10), ("ds_0599", 3, 12), ("calf_raise", 3, 10)])],
            keywords: ["ppl", "푸시", "풀", "레그", "밀당"]),
        TrainingProgram(
            id: "muscle-ppl3", name: "PPL 3일", summary: "밀기·당기기·하체를 주 1번씩. 바쁜 주에도 전신을 한 번",
            category: .muscle, split: 3, schedule: .weekdays(mwf),
            days: [d("밀기", [("bench_press", 4, 8), ("shoulder_press", 3, 10), ("ds_0314", 3, 10), ("lateral_raise", 3, 15), ("triceps_pushdown", 3, 12)]),
                   d("당기기", [("ds_0032", 3, 5), ("pull_up", 3, 8), ("ds_0027", 3, 8), ("lat_pulldown", 3, 10), ("biceps_curl", 3, 12)]),
                   d("하체", [("squat", 4, 8), ("romanian_deadlift", 3, 10), ("leg_press", 3, 12), ("leg_curl", 3, 12), ("calf_raise", 4, 15)])],
            keywords: ["ppl", "푸시", "풀", "레그", "밀당"]),
        TrainingProgram(
            id: "muscle-ppl-rotation", name: "PPL 3일 운동 1일 휴식", summary: "요일에 매이지 않고 밀기·당기기·하체 다음 하루 쉬어요",
            category: .muscle, split: 3, schedule: .rotation(rest: [0, 0, 1]),
            days: [d("밀기", [("incline_bench_press", 4, 8), ("dumbbell_press", 3, 10), ("shoulder_press", 3, 10), ("lateral_raise", 4, 15), ("ds_0251", 3, 12)]),
                   d("당기기", [("lat_pulldown", 4, 10), ("ds_0027", 4, 8), ("seated_row", 3, 12), ("ds_0383", 3, 15), ("ds_0318", 3, 12)]),
                   d("하체", [("squat", 4, 8), ("ds_0046", 3, 10), ("ds_0599", 3, 12), ("ds_0585", 3, 15), ("calf_raise", 4, 12)])],
            keywords: ["ppl", "순환", "푸시", "풀", "레그"]),
        TrainingProgram(
            id: "muscle-upper-lower", name: "상하체 4일", summary: "상체·하체를 주 2번씩, 8~12회 중심으로 크기를 키워요",
            category: .muscle, isPopular: true, split: 2, schedule: .weekdays(fourDays),
            days: [d("상체 A", [("bench_press", 4, 8), ("ds_0027", 4, 8), ("shoulder_press", 3, 10), ("lat_pulldown", 3, 10), ("biceps_curl", 3, 12), ("triceps_pushdown", 3, 12)]),
                   d("하체 A", [("squat", 4, 8), ("romanian_deadlift", 3, 10), ("leg_press", 3, 12), ("leg_curl", 3, 12), ("calf_raise", 3, 15)]),
                   d("상체 B", [("ds_0314", 4, 10), ("pull_up", 4, 8), ("ds_2137", 3, 10), ("seated_row", 3, 12), ("lateral_raise", 3, 15), ("ds_0194", 3, 12)]),
                   d("하체 B", [("ds_0032", 3, 5), ("ds_0336", 3, 10), ("ds_0585", 3, 12), ("ds_0599", 3, 12), ("hip_thrust", 3, 10)])],
            keywords: ["상하체", "2분할", "근비대"]),
        TrainingProgram(
            id: "muscle-classic3", name: "3분할 클래식", summary: "가슴·삼두 / 등·이두 / 하체·어깨. 가장 흔한 3분할",
            category: .muscle, isPopular: true, split: 3, schedule: .weekdays(mwf),
            days: [d("가슴과 삼두", [("bench_press", 4, 8), ("incline_bench_press", 3, 10), ("chest_fly", 3, 12), ("triceps_pushdown", 3, 12), ("ds_0061", 3, 10)]),
                   d("등과 이두", [("lat_pulldown", 4, 10), ("seated_row", 3, 10), ("pull_up", 3, 8), ("biceps_curl", 3, 12), ("ds_0313", 3, 12)]),
                   d("하체와 어깨", [("squat", 4, 8), ("leg_press", 3, 12), ("leg_curl", 3, 12), ("shoulder_press", 3, 10), ("lateral_raise", 3, 15)])],
            keywords: ["3분할", "가슴", "등", "하체"]),
        TrainingProgram(
            id: "muscle-chest-back3", name: "가슴·등 3분할", summary: "가슴·등 / 어깨·팔 / 하체. 앞뒤를 같이 몰아 쳐요",
            category: .muscle, split: 3, schedule: .weekdays(mwf),
            days: [d("가슴과 등", [("bench_press", 4, 8), ("pull_up", 4, 8), ("incline_bench_press", 3, 10), ("ds_0027", 3, 10), ("ds_0308", 3, 12)]),
                   d("어깨와 팔", [("shoulder_press", 4, 10), ("lateral_raise", 4, 15), ("ds_0383", 3, 15), ("ds_0031", 3, 10), ("ds_0061", 3, 10)]),
                   d("하체", [("squat", 4, 8), ("romanian_deadlift", 3, 10), ("leg_press", 3, 12), ("leg_curl", 3, 12), ("calf_raise", 4, 15)])],
            keywords: ["3분할", "가슴", "등", "어깨", "팔"]),
        TrainingProgram(
            id: "muscle-split4", name: "4분할 부위별", summary: "가슴 / 등 / 어깨·팔 / 하체. 부위마다 4종목씩",
            category: .muscle, split: 4, schedule: .weekdays(fourDays),
            days: [d("가슴", [("bench_press", 4, 8), ("incline_bench_press", 3, 10), ("dumbbell_press", 3, 10), ("chest_fly", 3, 12)]),
                   d("등", [("pull_up", 4, 8), ("lat_pulldown", 3, 10), ("seated_row", 3, 10), ("romanian_deadlift", 3, 10)]),
                   d("어깨와 팔", [("shoulder_press", 4, 10), ("lateral_raise", 3, 15), ("biceps_curl", 3, 12), ("triceps_pushdown", 3, 12)]),
                   d("하체", [("squat", 4, 8), ("leg_press", 3, 12), ("leg_curl", 3, 12), ("hip_thrust", 3, 10), ("calf_raise", 3, 15)])],
            keywords: ["4분할", "부위별"]),
        TrainingProgram(
            id: "muscle-split4-alt", name: "4분할 격일", summary: "가슴·삼두 / 등·이두 / 하체 / 어깨. 하루 운동하고 하루 쉬어요",
            category: .muscle, split: 4, schedule: .rotation(rest: [1, 1, 1, 1]),
            days: [d("가슴과 삼두", [("bench_press", 4, 8), ("ds_0314", 3, 10), ("ds_0596", 3, 12), ("ds_0200", 3, 12)]),
                   d("등과 이두", [("ds_0027", 4, 8), ("lat_pulldown", 3, 10), ("seated_row", 3, 12), ("ds_0285", 3, 12)]),
                   d("하체", [("squat", 4, 8), ("leg_press", 3, 12), ("ds_0585", 3, 12), ("leg_curl", 3, 12), ("calf_raise", 3, 15)]),
                   d("어깨", [("ds_0091", 4, 8), ("lateral_raise", 4, 15), ("ds_0602", 3, 15), ("ds_0120", 3, 12)])],
            keywords: ["4분할", "격일", "순환"]),
        TrainingProgram(
            id: "muscle-split5", name: "5분할 부위별", summary: "가슴 / 등 / 어깨 / 팔 / 하체를 하루씩. 부위당 주 1회 몰아서",
            category: .muscle, split: 5, schedule: .weekdays(weekdaysOnly),
            days: [d("가슴", [("bench_press", 4, 8), ("incline_bench_press", 3, 10), ("ds_0308", 3, 12), ("ds_0251", 3, 12)]),
                   d("등", [("pull_up", 4, 8), ("ds_0027", 4, 8), ("lat_pulldown", 3, 10), ("seated_row", 3, 12)]),
                   d("어깨", [("shoulder_press", 4, 10), ("lateral_raise", 4, 15), ("ds_0383", 3, 15), ("ds_0406", 3, 12)]),
                   d("팔", [("ds_0031", 4, 10), ("ds_0061", 4, 10), ("ds_0313", 3, 12), ("triceps_pushdown", 3, 12)]),
                   d("하체", [("squat", 4, 8), ("leg_press", 3, 12), ("leg_curl", 3, 12), ("ds_0585", 3, 12), ("calf_raise", 3, 15)])],
            keywords: ["5분할", "부위별", "보디빌딩"]),
        TrainingProgram(
            id: "muscle-hybrid5", name: "상하체 + PPL 5일", summary: "주 초반 상체·하체, 후반 밀기·당기기·하체로 하체 주 2회",
            category: .muscle, split: 5, schedule: .weekdays(weekdaysOnly),
            days: [d("상체", [("bench_press", 4, 6), ("ds_0027", 4, 6), ("ds_0091", 3, 8), ("pull_up", 3, 8)]),
                   d("하체", [("squat", 4, 6), ("romanian_deadlift", 3, 8), ("leg_press", 3, 10), ("calf_raise", 3, 12)]),
                   d("밀기", [("ds_0314", 4, 10), ("ds_0596", 3, 12), ("lateral_raise", 4, 15), ("ds_0194", 3, 12)]),
                   d("당기기", [("lat_pulldown", 4, 10), ("seated_row", 3, 12), ("ds_0383", 3, 15), ("biceps_curl", 3, 12)]),
                   d("하체 펌핑", [("ds_0046", 3, 12), ("ds_0585", 3, 15), ("ds_0599", 3, 15), ("hip_thrust", 3, 12)])],
            keywords: ["상하체", "ppl", "5일"]),
        TrainingProgram(
            id: "muscle-upper-focus", name: "상체 집중 4일", summary: "상체 3일 + 하체 1일. 가슴·등·어깨를 따로 키우고 싶을 때",
            category: .muscle, split: 4, schedule: .weekdays(fourDays),
            days: [d("가슴과 삼두", [("bench_press", 4, 8), ("ds_0314", 3, 10), ("chest_fly", 3, 12), ("ds_0251", 3, 10), ("triceps_pushdown", 3, 12)]),
                   d("하체", [("squat", 4, 8), ("romanian_deadlift", 3, 10), ("leg_press", 3, 12), ("calf_raise", 3, 15)]),
                   d("등과 이두", [("pull_up", 4, 8), ("ds_0027", 3, 8), ("lat_pulldown", 3, 12), ("biceps_curl", 3, 12), ("ds_0313", 3, 12)]),
                   d("어깨와 팔", [("ds_0091", 4, 8), ("lateral_raise", 4, 15), ("ds_0383", 3, 15), ("ds_0447", 3, 12), ("ds_0194", 3, 12)])],
            keywords: ["상체", "가슴", "등", "어깨"]),
        TrainingProgram(
            id: "muscle-glute", name: "하체·엉덩이 집중 4일", summary: "하체 2일은 엉덩이와 허벅지 뒤쪽, 상체 2일은 가볍게",
            category: .muscle, isPopular: true, split: 2, schedule: .weekdays(fourDays),
            days: [d("하체 · 엉덩이", [("hip_thrust", 4, 10), ("romanian_deadlift", 3, 10), ("ds_2368", 3, 12), ("ds_0597", 3, 15)]),
                   d("상체 A", [("lat_pulldown", 3, 12), ("dumbbell_press", 3, 12), ("seated_row", 3, 12), ("lateral_raise", 3, 15)]),
                   d("하체 · 허벅지", [("squat", 4, 8), ("ds_0431", 3, 10), ("leg_curl", 3, 12), ("leg_press", 3, 15), ("ds_0597", 3, 15)]),
                   d("상체 B", [("shoulder_press", 3, 12), ("ds_0293", 3, 12), ("ds_0577", 3, 12), ("ds_0872", 3, 15)])],
            keywords: ["엉덩이", "힙", "둔근", "하체", "여성"]),
    ]

    // MARK: - 홈트

    static let home: [TrainingProgram] = [
        TrainingProgram(
            id: "home-bodyweight-full", name: "맨몸 전신 3일", summary: "장비 없이 푸시업·스쿼트·로우·브릿지로 전신을",
            category: .home, isPopular: true, split: 1, schedule: .weekdays(mwf),
            days: [d("맨몸 전신", [("ds_0662", 3, 12), ("ds_2368", 3, 12), ("ds_3166", 3, 12), ("ds_3561", 3, 15), ("ds_0872", 3, 15)])],
            keywords: ["맨몸", "집", "장비 없이", "전신"]),
        TrainingProgram(
            id: "home-bodyweight-ul", name: "맨몸 상하체 4일", summary: "푸시업 변형과 런지·점프로 상체·하체를 나눠요",
            category: .home, split: 2, schedule: .weekdays(fourDays),
            days: [d("맨몸 상체", [("ds_0662", 4, 12), ("ds_0279", 3, 10), ("ds_3166", 4, 12), ("ds_0259", 3, 10), ("ds_1771", 3, 12)]),
                   d("맨몸 하체", [("ds_2368", 4, 12), ("ds_3470", 3, 12), ("ds_3561", 3, 15), ("ds_0514", 3, 12), ("ds_1373", 3, 20)])],
            keywords: ["맨몸", "집", "상하체"]),
        TrainingProgram(
            id: "home-circuit", name: "맨몸 서킷 20분", summary: "6종목을 쉬지 않고 돌려 체지방을 태워요. 15회 3바퀴",
            category: .home, split: 1, schedule: .weekdays(mwf),
            days: [d("서킷", [("ds_1160", 3, 10), ("ds_0514", 3, 15), ("ds_0662", 3, 12), ("ds_0630", 3, 20), ("ds_3223", 3, 20), ("ds_0872", 3, 15)])],
            keywords: ["맨몸", "다이어트", "유산소", "서킷", "체지방"]),
        TrainingProgram(
            id: "home-dumbbell-full", name: "덤벨 전신 3일", summary: "덤벨 한 쌍으로 A·B 전신을 번갈아",
            category: .home, isPopular: true, split: 1, schedule: .weekdays(mwf),
            days: [d("덤벨 전신 A", [("ds_1760", 4, 10), ("dumbbell_press", 4, 10), ("ds_0293", 4, 10), ("lateral_raise", 3, 15)]),
                   d("덤벨 전신 B", [("ds_1459", 4, 10), ("shoulder_press", 3, 10), ("ds_0292", 3, 10), ("ds_0336", 3, 10), ("biceps_curl", 3, 12)])],
            keywords: ["덤벨", "집", "전신"]),
        TrainingProgram(
            id: "home-dumbbell-ul", name: "덤벨 상하체 4일", summary: "덤벨만으로 상체·하체를 주 2번씩",
            category: .home, split: 2, schedule: .weekdays(fourDays),
            days: [d("덤벨 상체", [("dumbbell_press", 4, 10), ("ds_0293", 4, 10), ("shoulder_press", 3, 10), ("ds_0308", 3, 12), ("ds_0313", 3, 12), ("ds_0330", 3, 12)]),
                   d("덤벨 하체", [("ds_1760", 4, 12), ("ds_1459", 4, 10), ("ds_0336", 3, 10), ("ds_0431", 3, 10), ("ds_0417", 4, 15)])],
            keywords: ["덤벨", "집", "상하체"]),
        TrainingProgram(
            id: "home-dumbbell-ppl", name: "덤벨 PPL 3일", summary: "덤벨로 밀기·당기기·하체를 하루씩",
            category: .home, split: 3, schedule: .weekdays(mwf),
            days: [d("덤벨 밀기", [("dumbbell_press", 4, 10), ("ds_2137", 3, 10), ("ds_0314", 3, 10), ("lateral_raise", 3, 15), ("ds_0330", 3, 12)]),
                   d("덤벨 당기기", [("ds_0293", 4, 10), ("ds_0292", 3, 10), ("ds_0383", 3, 15), ("ds_0406", 3, 12), ("ds_0285", 3, 12)]),
                   d("덤벨 하체", [("ds_0413", 4, 10), ("ds_1459", 3, 10), ("ds_0336", 3, 10), ("ds_0417", 4, 15)])],
            keywords: ["덤벨", "집", "ppl"]),
        TrainingProgram(
            id: "home-pullup-bar", name: "철봉 홈트 3일", summary: "문틀 철봉 하나로 당기기까지. 턱걸이·딥스·다리",
            category: .home, split: 2, schedule: .weekdays(mwf),
            days: [d("당기기와 다리", [("pull_up", 4, 6), ("ds_1326", 3, 8), ("ds_0472", 3, 10), ("ds_2368", 3, 12), ("ds_3470", 3, 12)]),
                   d("밀기와 코어", [("ds_0662", 4, 15), ("ds_0814", 3, 12), ("ds_0283", 3, 10), ("ds_0514", 3, 12), ("ds_0630", 3, 20)])],
            keywords: ["철봉", "턱걸이", "집", "맨몸"]),
        TrainingProgram(
            id: "home-core", name: "복근·코어 3일", summary: "크런치·레그레이즈·트위스트로 복근을 집중해서",
            category: .home, split: 1, schedule: .weekdays(mwf),
            days: [d("코어", [("ds_0274", 3, 20), ("ds_0872", 3, 15), ("ds_0620", 3, 12), ("ds_0687", 3, 20), ("ds_0276", 3, 12), ("ds_0630", 3, 20)])],
            keywords: ["복근", "코어", "뱃살", "맨몸"]),
        TrainingProgram(
            id: "home-kettlebell", name: "케틀벨 전신 3일", summary: "케틀벨 하나로 스윙·스쿼트·프레스·로우",
            category: .home, split: 1, schedule: .weekdays(mwf),
            days: [d("케틀벨 전신", [("ds_0549", 4, 15), ("ds_0534", 4, 10), ("ds_0553", 3, 8), ("ds_1345", 3, 10), ("ds_0536", 3, 10)])],
            keywords: ["케틀벨", "집", "전신"]),
    ]

    // MARK: - 초보자

    static let beginner: [TrainingProgram] = [
        TrainingProgram(
            id: "beginner-machine", name: "헬스 첫 달 머신 전신", summary: "머신 6개로 부위마다 한 종목씩. 자세를 익히는 첫 달용",
            category: .beginner, isPopular: true, split: 1, schedule: .weekdays(mwf),
            days: [d("머신 전신", [("leg_press", 3, 12), ("ds_0577", 3, 12), ("lat_pulldown", 3, 12), ("ds_0603", 2, 12), ("leg_curl", 2, 12), ("seated_row", 2, 12)])],
            keywords: ["초보", "머신", "처음", "전신", "헬린이"]),
        TrainingProgram(
            id: "beginner-full-ab", name: "초보 전신 A·B", summary: "바벨 기본 동작을 10회씩 A·B로 번갈아 익혀요",
            category: .beginner, split: 1, schedule: .weekdays(mwf),
            days: [d("전신 A", [("squat", 3, 10), ("bench_press", 3, 10), ("seated_row", 3, 10), ("ds_0872", 2, 15)]),
                   d("전신 B", [("romanian_deadlift", 3, 10), ("shoulder_press", 3, 10), ("lat_pulldown", 3, 10), ("leg_press", 3, 12)])],
            keywords: ["초보", "전신", "바벨", "a/b"]),
        TrainingProgram(
            id: "beginner-twice", name: "주 2회 전신", summary: "주 2번만 가도 큰 근육을 다 쓰는 6종목",
            category: .beginner, split: 1, schedule: .weekdays([3, 6]),
            days: [d("전신", [("squat", 3, 10), ("dumbbell_press", 3, 10), ("lat_pulldown", 3, 10), ("romanian_deadlift", 3, 10), ("shoulder_press", 3, 10), ("ds_0872", 3, 15)])],
            keywords: ["초보", "바쁜", "주 2회", "전신", "직장인"]),
        TrainingProgram(
            id: "beginner-office", name: "직장인 1시간 전신", summary: "퇴근 후 한 시간. 쉬는 시간 짧게, 기본 운동만",
            category: .beginner, isPopular: true, split: 1, schedule: .weekdays(mwf),
            days: [d("1시간 전신", [("squat", 3, 8), ("bench_press", 3, 8), ("ds_0027", 3, 8), ("shoulder_press", 3, 10), ("leg_curl", 2, 12)])],
            keywords: ["직장인", "바쁜", "1시간", "전신", "초보"]),
        TrainingProgram(
            id: "beginner-ul", name: "초보 상하체 4일", summary: "머신과 덤벨로 상체·하체를 나눠 무리 없이",
            category: .beginner, split: 2, schedule: .weekdays(fourDays),
            days: [d("상체", [("ds_0577", 3, 12), ("lat_pulldown", 3, 12), ("ds_0603", 3, 12), ("seated_row", 3, 12), ("biceps_curl", 2, 12), ("triceps_pushdown", 2, 12)]),
                   d("하체", [("leg_press", 3, 12), ("ds_1760", 3, 12), ("leg_curl", 3, 12), ("ds_0585", 3, 12), ("calf_raise", 3, 15)])],
            keywords: ["초보", "상하체", "머신"]),
        TrainingProgram(
            id: "beginner-split3", name: "초보 3분할 주 3일", summary: "가슴·삼두 / 등·이두 / 하체·어깨를 머신 위주로",
            category: .beginner, split: 3, schedule: .weekdays(mwf),
            days: [d("가슴과 삼두", [("ds_0577", 3, 12), ("ds_0596", 3, 12), ("dumbbell_press", 3, 10), ("triceps_pushdown", 3, 12)]),
                   d("등과 이두", [("lat_pulldown", 3, 12), ("seated_row", 3, 12), ("ds_0293", 3, 10), ("biceps_curl", 3, 12)]),
                   d("하체와 어깨", [("leg_press", 3, 12), ("leg_curl", 3, 12), ("ds_0603", 3, 12), ("lateral_raise", 3, 15)])],
            keywords: ["초보", "3분할", "머신"]),
        TrainingProgram(
            id: "beginner-fatloss", name: "체중 감량 전신 3일", summary: "15회 가볍게, 쉬는 시간 짧게. 근육은 지키고 살은 빼요",
            category: .beginner, split: 1, schedule: .weekdays(mwf),
            days: [d("감량 전신 A", [("leg_press", 3, 15), ("ds_0577", 3, 15), ("lat_pulldown", 3, 15), ("ds_1460", 3, 12), ("ds_0630", 3, 20)]),
                   d("감량 전신 B", [("ds_1760", 3, 15), ("ds_0603", 3, 15), ("seated_row", 3, 15), ("ds_0549", 3, 15), ("ds_0274", 3, 20)])],
            keywords: ["다이어트", "감량", "체지방", "초보"]),
    ]
}
