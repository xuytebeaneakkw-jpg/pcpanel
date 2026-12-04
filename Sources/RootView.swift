import SwiftUI

struct RootView: View {
    @EnvironmentObject var s: Session
    @StateObject private var updates = UpdateChecker()
    @AppStorage("theme") private var themeIndex = 0

    private var theme: Theme { themes[themeIndex % themes.count] }

    var body: some View {
        ZStack {
            GlassBackground(theme: theme)

            Group {
                if s.token.isEmpty && !s.demo {
                    LoginView()
                        .transition(.opacity.combined(with: .scale(scale: 0.98)))
                } else {
                    ControlView(themeIndex: $themeIndex)
                        .transition(.opacity.combined(with: .scale(scale: 1.02)))
                }
            }
        }
        .overlay(alignment: .bottom) { ToastView() }
        .tint(theme.accent)
        .environmentObject(updates)
        .animation(.easeInOut(duration: 0.45), value: s.token.isEmpty)
        .animation(.easeInOut(duration: 0.45), value: s.demo)
        .animation(.easeInOut(duration: 0.6), value: themeIndex)
        .sheet(isPresented: $updates.showSheet) {
            UpdatesSheet()
                .environmentObject(updates)
        }
        .task {
            await updates.check()
        }
    }
}
