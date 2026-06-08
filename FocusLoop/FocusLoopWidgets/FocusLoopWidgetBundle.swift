import WidgetKit
import SwiftUI

/// Entry point for the widget extension. Bundles the home-screen widget and the Live Activity.
@main
struct FocusLoopWidgetBundle: WidgetBundle {
    var body: some Widget {
        NextActionWidget()
        FocusLiveActivity()
    }
}

/// Brand teal, hardcoded here since the widget bundle doesn't share the app's asset catalog.
enum WidgetBrand {
    static let accent = Color(red: 0.157, green: 0.616, blue: 0.580)
    static let accentDark = Color(red: 0.310, green: 0.788, blue: 0.749)
}
