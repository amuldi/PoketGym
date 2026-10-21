import Foundation

/// Pulls numbers out of OCR text from a body-composition analyzer result sheet (Korean or
/// English layouts). Values are only suggestions; the user confirms them before saving.
enum BodyCompositionSheetParser {
    static func parse(_ text: String) -> BodyCompositionDraft {
        let t = text.replacingOccurrences(of: ",", with: ".")
        var d = BodyCompositionDraft(source: .scan)
        d.heightCm = number(in: t, labels: ["신장", "키", "Height"], range: 120...230)
        d.weightKg = number(in: t, labels: ["체중", "Weight"], range: 30...250)
        d.skeletalMuscleKg = number(in: t, labels: ["골격근량", "Skeletal Muscle Mass", "SMM"], range: 5...120)
        d.bodyFatMassKg = number(in: t, labels: ["체지방량", "Body Fat Mass"], range: 1...150)
        d.bodyFatPercent = number(in: t, labels: ["체지방률", "Percent Body Fat", "PBF"], range: 3...60)
        d.sex = sex(in: t)
        return d
    }

    /// First number in `range` that follows one of `labels` within a few characters.
    static func number(in text: String, labels: [String], range: ClosedRange<Double>) -> Double? {
        for label in labels {
            let spaced = label.map { $0 == " " ? "\\s*" : NSRegularExpression.escapedPattern(for: String($0)) + "\\s*" }.joined()
            guard let regex = try? NSRegularExpression(pattern: spaced + "[^0-9\\n]{0,14}(?:\\n[^0-9\\n]{0,6})?(\\d{1,3}(?:\\.\\d{1,2})?)",
                                                       options: [.caseInsensitive]) else { continue }
            let ns = text as NSString
            for match in regex.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
                if let value = Double(ns.substring(with: match.range(at: 1))), range.contains(value) {
                    return value
                }
            }
        }
        return nil
    }

    static func sex(in text: String) -> BiologicalSex? {
        let ns = text as NSString
        let patterns: [(String, BiologicalSex)] = [
            ("성\\s*별[^가-힣A-Za-z]{0,4}남", .male), ("성\\s*별[^가-힣A-Za-z]{0,4}여", .female),
            ("Gender[^A-Za-z]{0,4}(M\\b|Male)", .male), ("Gender[^A-Za-z]{0,4}(F\\b|Female)", .female),
            ("Sex[^A-Za-z]{0,4}(M\\b|Male)", .male), ("Sex[^A-Za-z]{0,4}(F\\b|Female)", .female),
        ]
        for (pattern, sex) in patterns {
            if let r = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
               r.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)) != nil {
                return sex
            }
        }
        return nil
    }
}
