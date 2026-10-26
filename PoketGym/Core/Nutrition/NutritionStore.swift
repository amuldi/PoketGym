import Foundation
import UIKit

/// Meals, creatine days and the nutrition profile. Small data, so one JSON file and one JPEG per
/// photo in Application Support; with no directory (tests, demo) everything stays in memory.
@MainActor
@Observable
final class NutritionStore {
    private struct Blob: Codable {
        var profile: NutritionProfile?
        var meals: [Meal] = []
        /// Days the creatine was taken, as "yyyy-MM-dd".
        var creatineDays: Set<String> = []
        var presets: [FoodPreset] = []
    }

    private var blob: Blob { didSet { version &+= 1 } }
    /// Bumped on every change, for views and the reminder scheduling that react to it.
    private(set) var version = 0
    @ObservationIgnored private let directory: URL?
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private let thumbs = NSCache<NSString, UIImage>()

    static func defaultDirectory() -> URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?.appendingPathComponent("Nutrition")
    }

    init(directory: URL? = NutritionStore.defaultDirectory(), calendar: Calendar = .current) {
        self.directory = directory
        self.calendar = calendar
        if let directory, let data = try? Data(contentsOf: directory.appendingPathComponent("nutrition.json")),
           let loaded = try? JSONDecoder().decode(Blob.self, from: data) {
            blob = loaded
        } else {
            blob = Blob()
        }
    }

    // MARK: Profile

    var profile: NutritionProfile? {
        get { blob.profile }
        set { blob.profile = newValue; save() }
    }

    /// Keeps sex, height and weight in step with the latest body measurement (Health app, scale or manual
    /// entry), so the goals follow the body without a second place to type them.
    func syncBody(from body: BodyComposition?) {
        guard var p = blob.profile, let body, p.sex != body.sex || p.heightCm != body.heightCm || p.weightKg != body.weightKg else { return }
        p.sex = body.sex; p.heightCm = body.heightCm; p.weightKg = body.weightKg
        blob.profile = p
        save()
    }

    /// The day's goals; nil until the profile is set.
    func targets(trained: Bool) -> NutritionTargets? {
        profile.map { NutritionCalculator.targets(for: $0, trained: trained) }
    }

    // MARK: Meals

    func meals(on day: Date) -> [Meal] {
        blob.meals.filter { calendar.isDate($0.date, inSameDayAs: day) }.sorted { $0.date < $1.date }
    }

    func totals(on day: Date) -> Macros {
        meals(on: day).reduce(Macros()) { $0 + $1.macros }
    }

    func add(_ meal: Meal) {
        blob.meals.append(meal)
        remember(meal)
        save()
    }

    func update(_ meal: Meal) {
        guard let i = blob.meals.firstIndex(where: { $0.id == meal.id }) else { return add(meal) }
        if let old = blob.meals[i].photoFile, old != meal.photoFile { removePhoto(old) }
        blob.meals[i] = meal
        remember(meal)
        save()
    }

    func delete(id: UUID) {
        guard let meal = blob.meals.first(where: { $0.id == id }) else { return }
        meal.photoFile.map(removePhoto)
        blob.meals.removeAll { $0.id == id }
        save()
    }

    /// The most recent meal of the day that has a photo, for the calendar cell.
    func lastPhotoMeal(on day: Date) -> Meal? {
        meals(on: day).last { $0.photoFile != nil }
    }

    /// Foods to add with one tap: what was eaten lately, then the stock list, six in all.
    var quickFoods: [FoodPreset] {
        var seen = Set<String>(), result: [FoodPreset] = []
        for preset in blob.presets.reversed() + FoodPreset.defaults where seen.insert(preset.name).inserted {
            result.append(preset)
        }
        return Array(result.prefix(6))
    }

    private func remember(_ meal: Meal) {
        let name = meal.name.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty, !meal.macros.isEmpty else { return }
        blob.presets.removeAll { $0.name == name }
        blob.presets.append(FoodPreset(name: name, macros: meal.macros))
        if blob.presets.count > 30 { blob.presets.removeFirst(blob.presets.count - 30) }
    }

    // MARK: Creatine

    func creatineTaken(on day: Date) -> Bool { blob.creatineDays.contains(key(day)) }

    func setCreatine(_ taken: Bool, on day: Date) {
        if taken { blob.creatineDays.insert(key(day)) } else { blob.creatineDays.remove(key(day)) }
        save()
    }

    /// Consecutive days with creatine up to today (or up to yesterday while today is still open).
    func creatineStreak(now: Date = .now) -> Int {
        var day = calendar.startOfDay(for: now)
        if !creatineTaken(on: day) { day = calendar.date(byAdding: .day, value: -1, to: day) ?? day }
        var count = 0
        while creatineTaken(on: day), count < 3650 {
            count += 1
            day = calendar.date(byAdding: .day, value: -1, to: day) ?? day
        }
        return count
    }

    private func key(_ day: Date) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: day)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    // MARK: Status

    func status(on day: Date, trained: Bool) -> NutritionDayStatus {
        let meals = meals(on: day)
        var status = NutritionDayStatus(hasMeals: !meals.isEmpty, creatine: creatineTaken(on: day))
        if let targets = targets(trained: trained), !meals.isEmpty {
            let total = meals.reduce(Macros()) { $0 + $1.macros }
            status.proteinHit = Double(total.protein) >= Double(targets.protein) * 0.9
            status.kcalHit = (Double(targets.kcal) * 0.9...Double(targets.kcal) * 1.15).contains(Double(total.kcal))
        }
        return status
    }

    // MARK: Photos

    private var photoDirectory: URL? { directory?.appendingPathComponent("MealPhotos") }

    /// Stores a downscaled JPEG and returns its file name.
    func savePhoto(_ image: UIImage) -> String? {
        guard let dir = photoDirectory else { return nil }
        let longest: CGFloat = 1280
        let scale = min(1, longest / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let scaled = UIGraphicsImageRenderer(size: size, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
        let name = UUID().uuidString + ".jpg"
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        guard (try? scaled.jpegData(compressionQuality: 0.8)?.write(to: dir.appendingPathComponent(name), options: .atomic)) != nil else { return nil }
        return name
    }

    /// A photo at most `side` points on its long edge, cached.
    func photo(_ file: String, side: CGFloat = 240) -> UIImage? {
        let cacheKey = "\(file)-\(Int(side))" as NSString
        if let hit = thumbs.object(forKey: cacheKey) { return hit }
        guard let url = photoDirectory?.appendingPathComponent(file), let image = UIImage(contentsOfFile: url.path) else { return nil }
        let scale = min(1, side * 3 / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let small = UIGraphicsImageRenderer(size: size, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
        thumbs.setObject(small, forKey: cacheKey)
        return small
    }

    private func removePhoto(_ file: String) {
        guard let url = photoDirectory?.appendingPathComponent(file) else { return }
        try? FileManager.default.removeItem(at: url)
    }

    // MARK: Saving

    private func save() {
        guard let directory else { return }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? JSONEncoder().encode(blob).write(to: directory.appendingPathComponent("nutrition.json"), options: .atomic)
    }
}
