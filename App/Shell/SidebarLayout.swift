import SwiftUI
import UIKit

enum SidebarLayout {
    /// Whether the root TabView shows a sidebar, where the favorite topics live. `.sidebarAdaptable` gives a
    /// sidebar only in regular width on iPad and Mac. On iPhone, including an unfolded iPhone Duo in regular
    /// width, it stays a tab bar, so the topics show as chips above the Feed instead.
    @MainActor static func isShown(_ sizeClass: UserInterfaceSizeClass?) -> Bool {
        sizeClass != .compact && UIDevice.current.userInterfaceIdiom != .phone
    }
}
