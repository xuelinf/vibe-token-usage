import SwiftUI
import VibeRadarCore

@main
struct VibeRadarApp: App {
    @StateObject private var viewModel = UsageViewModel()

    var body: some Scene {
        MenuBarExtra {
            RadarMenuView(viewModel: viewModel)
        } label: {
            Image(systemName: "sailboat.fill")
                .symbolRenderingMode(.monochrome)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.28), radius: 1, y: 1)
                .accessibilityLabel("AI航行日记")
        }
        .menuBarExtraStyle(.window)
    }
}
