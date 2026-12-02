import SwiftUI
import POPOSShared

func locationEntranceNotes(_ location: POPOSLocation) -> String? {
    let notes = LocationOverrides.override(for: location.name)?.accessNotesOverride
    let description = location.localizedDescription.isEmpty ? (location.fullDescription ?? location.description) : location.localizedDescription
    return POPOSEntranceInstructions.from(accessNotes: notes, description: description)
}
