import Foundation

public enum POPOSEntranceInstructions {
    /// Surface existing directions without inventing entrance or building access details.
    public static func from(accessNotes: String?, description: String) -> String? {
        if let notes = accessNotes?.trimmingCharacters(in: .whitespacesAndNewlines), !notes.isEmpty { return notes }
        let sentences = description.components(separatedBy: .newlines).flatMap { $0.components(separatedBy: ". ") }
        let directions = sentences.filter {
            $0.range(of: #"\b(entrance|enter|lobby|elevators?|staircase|escalators?|front desk|reception|accessible (by|via|through)|access (via|through)|reach(ed|able) (by|via|through))\b"#, options: [.regularExpression, .caseInsensitive]) != nil
        }
        return directions.isEmpty ? nil : directions.joined(separator: ". ")
    }
}
