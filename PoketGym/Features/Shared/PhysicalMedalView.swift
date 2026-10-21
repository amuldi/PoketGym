import SwiftUI

/// Physical grade medal image; a locked one is faded and gray.
struct PhysicalMedalView: View {
    let grade: PhysicalGrade
    var earned = true

    var body: some View {
        Image(grade.imageName)
            .resizable()
            .scaledToFit()
            .saturation(earned ? 1 : 0)
            .opacity(earned ? 1 : 0.3)
            .accessibilityLabel("\(grade.displayName) 메달\(earned ? "" : " 잠김")")
    }
}
