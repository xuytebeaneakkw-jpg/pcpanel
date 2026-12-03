import SwiftUI

struct RootView: View {
    @EnvironmentObject var s: Session
    @AppStorage("theme") private var themeIndex = 0

    private var theme: Theme { themes[themeIndex % themes.count] }

    var body: some View {
        ZStack {
            GlassBackground(theme: theme)
            if s.token.isEmpty && !s.demo {
                LoginView()
            } else {
                ControlView(themeIndex: $themeIndex)
            }
        }
        .overlay(alignment: .bottom) { ToastView() }
        .tint(theme.accent)
    }
}
