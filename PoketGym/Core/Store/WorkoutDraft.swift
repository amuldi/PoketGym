import Foundation
import Observation

/// What the workout screen holds between sets that is not a logged set yet: the planned rows the user
/// edited, which row is next, the open exercise and the rest timer. It lives in the store, not the
/// screen, so collapsing the workout or the app being closed keeps it; it is cleared with the workout.
@MainActor
@Observable
final class WorkoutDraft {
    struct Row: Codable, Equatable, Identifiable, Sendable {
        var id = UUID()
        var weight: Double?
        var reps: Int?
        var isWarmup = false
        var isDrop = false
        /// Cardio rows: time and distance instead of weight and reps.
        var minutes: Double?
        var km: Double?

        init(id: UUID = UUID(), weight: Double? = nil, reps: Int? = nil, isWarmup: Bool = false, isDrop: Bool = false,
             minutes: Double? = nil, km: Double? = nil) {
            self.id = id
            self.weight = weight
            self.reps = reps
            self.isWarmup = isWarmup
            self.isDrop = isDrop
            self.minutes = minutes
            self.km = km
        }

        // Drafts saved before drop sets and cardio still open.
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
            weight = try c.decodeIfPresent(Double.self, forKey: .weight)
            reps = try c.decodeIfPresent(Int.self, forKey: .reps)
            isWarmup = try c.decodeIfPresent(Bool.self, forKey: .isWarmup) ?? false
            isDrop = try c.decodeIfPresent(Bool.self, forKey: .isDrop) ?? false
            minutes = try c.decodeIfPresent(Double.self, forKey: .minutes)
            km = try c.decodeIfPresent(Double.self, forKey: .km)
        }
    }

    struct Rest: Codable, Equatable, Sendable {
        var end: Date
        var length: TimeInterval
    }

    /// Sets planned but not yet done, per exercise.
    var plans: [String: [Row]] = [:] { didSet { save() } }
    /// Which planned row the dock logs, per exercise.
    var current: [String: Int] = [:] { didSet { save() } }
    /// The exercise on screen.
    var selected: String? { didSet { save() } }
    var rest: Rest? { didSet { save() } }
    /// The working set just logged, waiting for an optional RPE during the rest.
    var rpeSetID: UUID? { didSet { save() } }
    /// Exercise -> its superset partner, both ways: a set of one is followed by a set of the other, rest after the pair.
    var supersets: [String: String] = [:] { didSet { save() } }

    @ObservationIgnored private let defaults: UserDefaults?
    @ObservationIgnored private var loading = false
    static let storageKey = "workoutDraft"

    private struct Stored: Codable {
        var plans: [String: [Row]]
        var current: [String: Int]
        var selected: String?
        var rest: Rest?
        var rpeSetID: UUID?
        var supersets: [String: String]?
    }

    /// `defaults == nil` keeps it in memory (tests, previews, demo data).
    init(defaults: UserDefaults? = nil, now: Date = .now) {
        self.defaults = defaults
        guard let data = defaults?.data(forKey: Self.storageKey),
              let stored = try? JSONDecoder().decode(Stored.self, from: data) else { return }
        loading = true
        plans = stored.plans
        current = stored.current
        selected = stored.selected
        // A rest that ran out while the app was closed is over.
        rest = stored.rest.flatMap { $0.end > now ? $0 : nil }
        rpeSetID = stored.rpeSetID
        supersets = stored.supersets ?? [:]
        loading = false
    }

    /// Pairs two exercises; each leaves any earlier pair first.
    func pair(_ a: String, _ b: String) {
        unpair(a)
        unpair(b)
        supersets[a] = b
        supersets[b] = a
    }

    func unpair(_ id: String) {
        guard let partner = supersets[id] else { return }
        supersets[id] = nil
        supersets[partner] = nil
    }

    func reset() {
        loading = true
        plans = [:]
        current = [:]
        selected = nil
        rest = nil
        rpeSetID = nil
        supersets = [:]
        loading = false
        defaults?.removeObject(forKey: Self.storageKey)
    }

    private func save() {
        guard !loading, let defaults else { return }
        let stored = Stored(plans: plans, current: current, selected: selected, rest: rest, rpeSetID: rpeSetID, supersets: supersets)
        if let data = try? JSONEncoder().encode(stored) { defaults.set(data, forKey: Self.storageKey) }
    }
}
