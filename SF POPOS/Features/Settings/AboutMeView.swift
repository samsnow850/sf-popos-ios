import SwiftUI

/// Host adapter; the reusable screen and all its resources live in about-the-developer.
struct AboutMeView: View {
    var profile: DeveloperProfile? = nil

    var body: some View {
        AboutTheDeveloperView(profile: profile)
            .hideTabBarWhenVisible()
    }
}
