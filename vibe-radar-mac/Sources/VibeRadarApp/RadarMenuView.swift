import AppKit
import SwiftUI
import VibeRadarCore

struct RadarMenuView: View {
    @ObservedObject var viewModel: UsageViewModel
    @AppStorage("vibeRadarPopoverHeight") private var popoverHeight = Double(VibeRadarLayout.popoverHeight)
    @State private var selectedAccount: AccountDetailKind?
    @State private var isHeroExpanded = false

    var body: some View {
        ZStack(alignment: .top) {
            VibeBackground()

            VStack(spacing: 0) {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 12) {
                        if let snapshot = viewModel.snapshot {
                            TerrainHeroCard(snapshot: snapshot, isExpanded: isHeroExpanded) {
                                withAnimation(.spring(response: 0.52, dampingFraction: 0.80)) {
                                    isHeroExpanded.toggle()
                                }
                            }
                            AccountRouteStack(snapshot: snapshot, selectedAccount: $selectedAccount)
                            MonthTrailCard(rows: MonthUsageBuilder.recentDaysRows(from: snapshot, days: VibeRadarLayout.recentUsageDays))
                        } else {
                            loadingState
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.top, 76)
                    .padding(.bottom, 12)
                }

                footer
            }

            topbar

            PopoverResizeHandle(height: $popoverHeight)
        }
        .frame(
            width: CGFloat(VibeRadarLayout.popoverWidth),
            height: CGFloat(popoverHeight)
        )
        .foregroundStyle(VibeColors.ink)
        .task {
            popoverHeight = clampedPopoverHeight(popoverHeight)
            viewModel.startAutoRefresh()
        }
    }

    private func clampedPopoverHeight(_ value: Double) -> Double {
        min(
            max(value, Double(VibeRadarLayout.minimumPopoverHeight)),
            Double(VibeRadarLayout.maximumPopoverHeight)
        )
    }

    private var topbar: some View {
        HStack(spacing: 10) {
            VibeRadarLogo(size: 32)

            VStack(alignment: .leading, spacing: 1) {
                Text("AI航行日记")
                    .font(.system(size: 20, weight: .semibold, design: .rounded))
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            IconButton(systemName: "arrow.clockwise", help: "刷新") {
                viewModel.refresh()
            }
            .disabled(viewModel.isLoading)

            IconButton(systemName: "power", help: "退出") {
                NSApplication.shared.terminate(nil)
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 58)
        .padding(.bottom, 18)
        .background(alignment: .top) {
            Rectangle()
                .fill(.ultraThinMaterial)
                .frame(height: 78)
                .mask(
                    LinearGradient(
                        stops: [
                            .init(color: .black, location: 0),
                            .init(color: .black, location: 0.72),
                            .init(color: .clear, location: 1)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
        }
    }

    private var loadingState: some View {
        HStack(spacing: 12) {
            ProgressView()
                .controlSize(.small)

            VStack(alignment: .leading, spacing: 4) {
                Text("正在生成今日航线")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                Text(viewModel.statusText)
                    .font(.caption)
                    .foregroundStyle(VibeColors.muted)
                    .lineLimit(2)
            }

            Spacer()
        }
        .padding(18)
        .frame(maxWidth: .infinity, minHeight: 140)
        .solidPanel(cornerRadius: 28)
    }

    private var footer: some View {
        HStack(spacing: 8) {
            Label(viewModel.statusText, systemImage: viewModel.isLoading ? "rays" : "checkmark.circle")
                .font(.caption2)
                .foregroundStyle(VibeColors.muted)
                .lineLimit(1)

            Spacer(minLength: 8)

            Button {
                viewModel.refresh()
            } label: {
                Label(viewModel.isLoading ? "刷新中" : "刷新", systemImage: "arrow.clockwise")
            }
            .font(.caption2)
            .buttonStyle(.plain)
            .foregroundStyle(VibeColors.muted)
            .disabled(viewModel.isLoading)
        }
        .padding(.horizontal, 14)
        .frame(height: 38)
    }
}

private enum AccountDetailKind {
    case gptCodex
    case claudeCode
}

private struct TerrainHeroCard: View {
    let snapshot: UsageSnapshot
    let isExpanded: Bool
    let action: () -> Void
    @State private var isHovering = false

    private var goal: DailyGoalProgress {
        DailyGoalProgress.build(from: snapshot)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ZStack {
                heroVisual
                    .frame(height: heroHeight)
                    .frame(maxWidth: .infinity)
                    .scaleEffect(isExpanded ? 1.08 : (isHovering ? 1.025 : 1))
                    .offset(y: isExpanded ? -5 : 0)
                    .clipped()

                LinearGradient(
                    colors: [.black.opacity(isExpanded ? 0.00 : 0.02), .black.opacity(isExpanded ? 0.76 : 0.70)],
                    startPoint: .top,
                    endPoint: .bottom
                )

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Spacer()
                        DateCapsule(date: snapshot.today.date)
                    }

                    Spacer(minLength: isExpanded ? 96 : 28)

                    HStack(alignment: .bottom) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("今日已消耗")
                                .font(.system(size: isExpanded ? 9 : 11, weight: .medium, design: .rounded))
                                .foregroundStyle(.white.opacity(0.82))
                            Text(TokenFormatter.chineseCompact(goal.currentTokens))
                                .font(.system(size: isExpanded ? 22 : 33, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(.white)
                                .lineLimit(1)
                                .minimumScaleFactor(0.68)
                        }
                        .frame(maxWidth: isExpanded ? 128 : .infinity, alignment: .leading)

                        Spacer(minLength: 8)

                        if !isExpanded {
                            MiniGoalRing(progress: goal.progress, percent: goal.percent)
                                .frame(width: 54, height: 54)
                                .transition(.scale.combined(with: .opacity))
                        }
                    }
                }
                .padding(isExpanded ? 16 : 14)

                if isExpanded {
                    VStack(spacing: 9) {
                        MiniGoalRing(progress: goal.progress, percent: goal.percent)
                            .frame(width: 94, height: 94)
                            .shadow(color: .black.opacity(0.20), radius: 18, y: 9)

                        Text("今日目标 1 亿 token，做出好玩的东西了吗？")
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.86))
                            .lineLimit(1)
                            .minimumScaleFactor(0.72)
                            .padding(.horizontal, 9)
                            .frame(height: 24)
                            .background(.black.opacity(0.46), in: Capsule())
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                    .offset(y: 9)
                    .transition(.scale(scale: 0.72).combined(with: .opacity))
                }
            }
            .frame(height: heroHeight)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))

            HStack(spacing: 8) {
                SourceCapsule(
                    label: "GPT",
                    value: snapshot.today.gptCodexTokens,
                    total: snapshot.today.totalTokens,
                    color: VibeColors.gptBlue
                )
                SourceCapsule(
                    label: "Claude",
                    value: snapshot.today.claudeCodeTokens,
                    total: snapshot.today.totalTokens,
                    color: VibeColors.claudeOrange
                )
            }
        }
        .padding(10)
        .solidPanel(cornerRadius: 30)
        .scaleEffect(isHovering ? 1.006 : 1)
        .onHover { isHovering = $0 }
        .onTapGesture(perform: action)
        .animation(.spring(response: 0.48, dampingFraction: 0.82), value: isExpanded)
        .animation(.easeOut(duration: 0.18), value: isHovering)
        .help("点击切换航行视图")
    }

    @ViewBuilder
    private var heroVisual: some View {
        if isExpanded, VibeAssets.url(named: "vibe-radar-hero-motion", withExtension: "mp4") != nil {
            LoopingVideoView(name: "vibe-radar-hero-motion", fileExtension: "mp4")
        } else {
            VibeAssetImage(name: "vibe-radar-hero") {
                LinearGradient(
                    colors: [VibeColors.softSurface, VibeColors.track],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
            .scaledToFill()
        }
    }

    private var heroHeight: CGFloat {
        isExpanded ? 234 : 154
    }
}

private struct MiniGoalRing: View {
    let progress: Double
    let percent: Int

    var body: some View {
        ZStack {
            Circle()
                .stroke(.white.opacity(0.24), lineWidth: 6)

            Circle()
                .trim(from: 0, to: progress)
                .stroke(
                    LinearGradient(
                        colors: [.white, VibeColors.goalGreen],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    style: StrokeStyle(lineWidth: 6, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))

            Text("\(percent)%")
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
        }
    }
}

private struct SourceCapsule: View {
    let label: String
    let value: Int
    let total: Int
    let color: Color

    var body: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)

            Text(label)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(VibeColors.ink)

            Spacer(minLength: 2)

            Text(shareText)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(VibeColors.muted)
                .monospacedDigit()
        }
        .padding(.horizontal, 10)
        .frame(height: 32)
        .frame(maxWidth: .infinity)
        .background(VibeColors.softSurface, in: Capsule())
    }

    private var shareText: String {
        guard total > 0 else { return "0%" }
        return "\(Int(round(Double(value) / Double(total) * 100)))%"
    }
}

private struct AccountRouteStack: View {
    let snapshot: UsageSnapshot
    @Binding var selectedAccount: AccountDetailKind?

    var body: some View {
        let metrics = HomeAccountMetrics.build(from: snapshot)

        VStack(spacing: 9) {
            HStack(spacing: 9) {
                AccountRouteCard(
                    isSelected: selectedAccount == .gptCodex,
                    markKind: .gptCodex,
                    title: "GPT / Codex",
                    subtitle: "Codex CLI",
                    todayText: TokenFormatter.chineseCompact(metrics.gptCodex.primaryTokens),
                    totalText: TokenFormatter.chineseCompact(metrics.gptCodex.totalTokens),
                    primaryLabel: "5h",
                    primary: snapshot.accounts.gptCodex.quota?["primary"],
                    secondaryLabel: "周",
                    secondary: snapshot.accounts.gptCodex.quota?["secondary"],
                    accent: VibeColors.gptBlue
                ) {
                    withAnimation(.spring(response: 0.46, dampingFraction: 0.84)) {
                        selectedAccount = selectedAccount == .gptCodex ? nil : .gptCodex
                    }
                }

                AccountRouteCard(
                    isSelected: selectedAccount == .claudeCode,
                    markKind: .claudeCode,
                    title: "Claude Code",
                    subtitle: "Cloak",
                    todayText: TokenFormatter.chineseCompact(metrics.claudeCode.primaryTokens),
                    totalText: TokenFormatter.chineseCompact(metrics.claudeCode.totalTokens),
                    primaryLabel: "会话",
                    primary: snapshot.accounts.claudeCode.quota?["session"],
                    secondaryLabel: "周",
                    secondary: snapshot.accounts.claudeCode.quota?["week_all_models"],
                    accent: VibeColors.claudeOrange
                ) {
                    withAnimation(.spring(response: 0.46, dampingFraction: 0.84)) {
                        selectedAccount = selectedAccount == .claudeCode ? nil : .claudeCode
                    }
                }
            }

            if let selectedAccount {
                switch selectedAccount {
                case .gptCodex:
                    AccountDetailCard(
                        title: "Codex 使用时段",
                        account: snapshot.accounts.gptCodex,
                        accent: VibeColors.gptBlue
                    )
                    .transition(.move(edge: .top).combined(with: .opacity))
                case .claudeCode:
                    AccountDetailCard(
                        title: "Claude 使用时段",
                        account: snapshot.accounts.claudeCode,
                        accent: VibeColors.claudeOrange
                    )
                    .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
        }
        .animation(.spring(response: 0.46, dampingFraction: 0.84), value: selectedAccount)
    }
}

private enum AccountMarkKind {
    case gptCodex
    case claudeCode
}

private struct AccountRouteCard: View {
    let isSelected: Bool
    let markKind: AccountMarkKind
    let title: String
    let subtitle: String
    let todayText: String
    let totalText: String
    let primaryLabel: String
    let primary: QuotaWindow?
    let secondaryLabel: String
    let secondary: QuotaWindow?
    let accent: Color
    let action: () -> Void
    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    AccountMarkIcon(kind: markKind, accent: accent)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                            .lineLimit(1)
                        Text(subtitle)
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundStyle(VibeColors.muted)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 0)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text(todayText)
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.58)
                    Text("累计 \(totalText)")
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundStyle(VibeColors.muted)
                        .lineLimit(1)
                }

                VStack(spacing: 7) {
                    quotaLine(label: primaryLabel, quota: primary)
                    quotaLine(label: secondaryLabel, quota: secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
        .solidPanel(cornerRadius: 24)
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(isSelected ? accent.opacity(0.42) : .clear, lineWidth: 1.5)
        }
        .scaleEffect(isHovering ? 1.018 : (isSelected ? 1.01 : 1))
        .offset(y: isHovering ? -1 : 0)
        .shadow(color: accent.opacity(isHovering || isSelected ? 0.12 : 0), radius: 14, y: 8)
        .onHover { isHovering = $0 }
        .animation(.spring(response: 0.32, dampingFraction: 0.78), value: isHovering)
        .animation(.spring(response: 0.42, dampingFraction: 0.84), value: isSelected)
    }

    private func quotaLine(label: String, quota: QuotaWindow?) -> some View {
        HStack(spacing: 8) {
            Text(label)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(VibeColors.muted)
                .frame(width: 44, alignment: .leading)

            QuotaBar(value: quota?.remainingPercent ?? 0, accent: accent)

            Text(quotaText(quota))
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(VibeColors.muted)
                .monospacedDigit()
                .frame(width: 40, alignment: .trailing)
        }
    }

    private func quotaText(_ quota: QuotaWindow?) -> String {
        guard let quota else { return "--" }
        return "\(Int(quota.remainingPercent))%"
    }
}

private struct AccountMarkIcon: View {
    let kind: AccountMarkKind
    let accent: Color

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            accent.opacity(0.18),
                            accent.opacity(0.06),
                            .white.opacity(0.88)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .stroke(.white.opacity(0.92), lineWidth: 1)
                }

            switch kind {
            case .gptCodex:
                providerIcon(name: "provider-chatgpt") {
                    GptRouteGlyph(accent: accent)
                }
            case .claudeCode:
                providerIcon(name: "provider-claude") {
                    ClaudeCompassGlyph(accent: accent)
                }
            }
        }
        .frame(width: 38, height: 38)
        .shadow(color: accent.opacity(0.10), radius: 8, y: 4)
        .accessibilityHidden(true)
    }

    private func providerIcon<Placeholder: View>(
        name: String,
        @ViewBuilder placeholder: @escaping () -> Placeholder
    ) -> some View {
        VibeAssetImage(name: name, placeholder: placeholder)
            .scaledToFit()
            .padding(kind == .gptCodex ? 7 : 6)
    }
}

private struct GptRouteGlyph: View {
    let accent: Color

    var body: some View {
        ZStack {
            Circle()
                .stroke(accent.opacity(0.22), lineWidth: 1.4)
                .frame(width: 24, height: 24)

            Circle()
                .trim(from: 0.12, to: 0.78)
                .stroke(accent, style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                .frame(width: 24, height: 24)
                .rotationEffect(.degrees(-28))

            ForEach(gptNodes, id: \.0) { _, x, y, size, opacity in
                Circle()
                    .fill(accent.opacity(opacity))
                    .frame(width: size, height: size)
                    .offset(x: x, y: y)
            }

            Circle()
                .fill(.white.opacity(0.95))
                .frame(width: 5.5, height: 5.5)
                .shadow(color: accent.opacity(0.25), radius: 3, y: 1)
        }
    }

    private var gptNodes: [(String, CGFloat, CGFloat, CGFloat, Double)] {
        [
            ("a", -10, 3, 5.5, 0.92),
            ("b", 8, -8, 4.5, 0.78),
            ("c", 9, 9, 3.8, 0.56)
        ]
    }
}

private struct ClaudeCompassGlyph: View {
    let accent: Color

    var body: some View {
        ZStack {
            ForEach(claudePetals, id: \.self) { angle in
                Capsule()
                    .fill(accent.opacity(angle == 45 ? 0.95 : 0.72))
                    .frame(width: 6, height: 17)
                    .offset(y: -7)
                    .rotationEffect(.degrees(angle))
            }

            Circle()
                .fill(.white.opacity(0.94))
                .frame(width: 8, height: 8)
                .overlay {
                    Circle()
                        .fill(accent.opacity(0.70))
                        .frame(width: 3.5, height: 3.5)
                }
        }
    }

    private var claudePetals: [Double] {
        [45, 135, 225, 315]
    }
}

private struct QuotaBar: View {
    let value: Double
    let accent: Color

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(VibeColors.track)
                Capsule()
                    .fill(accent)
                    .frame(width: max(4, proxy.size.width * CGFloat(min(max(value, 0), 100) / 100)))
            }
        }
        .frame(height: 7)
    }
}

private struct AccountDetailCard: View {
    let title: String
    let account: AccountUsage
    let accent: Color
    @State private var didAppear = false

    var body: some View {
        let rows = HourlyUsageBuilder.rows(from: account)
        let maxTotal = rows.map(\.totalTokens).max() ?? 0

        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                }

                Spacer()

                Text(maxTotal > 0 ? "峰值 \(TokenFormatter.chineseCompact(maxTotal))" : "暂无数据")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(VibeColors.muted)
            }

            HStack(alignment: .bottom, spacing: 5) {
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                    VStack(spacing: 5) {
                        Spacer(minLength: 0)
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(row.totalTokens > 0 ? accent.opacity(0.24 + row.intensity * 0.72) : VibeColors.track)
                            .frame(width: 8, height: didAppear ? max(4, 74 * CGFloat(row.intensity)) : 4)
                            .help("\(row.hour):00 · \(TokenFormatter.chineseCompact(row.totalTokens))")
                            .animation(
                                .spring(response: 0.48, dampingFraction: 0.78)
                                .delay(Double(index) * 0.012),
                                value: didAppear
                            )
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 86)

            HStack {
                Text("00")
                Spacer()
                Text("06")
                Spacer()
                Text("12")
                Spacer()
                Text("18")
                Spacer()
                Text("23")
            }
            .font(.system(size: 9, weight: .medium, design: .rounded))
            .foregroundStyle(VibeColors.muted)
            .monospacedDigit()
        }
        .padding(13)
        .solidPanel(cornerRadius: 22)
        .onAppear {
            didAppear = false
            withAnimation {
                didAppear = true
            }
        }
    }
}

private struct MonthTrailCard: View {
    let rows: [MonthUsageRow]

    private var columns: [GridItem] {
        Array(
            repeating: GridItem(
                .fixed(CGFloat(VibeRadarLayout.recentUsageCellSize)),
                spacing: CGFloat(VibeRadarLayout.recentUsageCellSpacing)
            ),
            count: VibeRadarLayout.recentUsageColumns
        )
    }

    var body: some View {
        let cells = MonthCellDescriptorBuilder.cells(from: rows)
        let totalTokens = rows.reduce(0) { $0 + $1.totalTokens }

        VStack(alignment: .leading, spacing: 11) {
            ZStack {
                HStack(spacing: 8) {
                    SolidPill(text: "\(rows.count)D", tint: VibeColors.ink)
                    Spacer()
                }

                Text("总消耗 \(TokenFormatter.chineseCompact(totalTokens))")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(VibeColors.ink.opacity(0.78))
                    .lineLimit(1)

                if let last = cells.last {
                    HStack {
                        Spacer()
                        Text("\(last.dayText) · \(TokenFormatter.chineseCompact(last.row.totalTokens))")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(VibeColors.muted)
                            .lineLimit(1)
                    }
                }
            }

            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(Array(cells.enumerated()), id: \.element.id) { index, cell in
                    ContributionCell(cell: cell, index: index)
                }
            }
            .frame(maxWidth: .infinity, alignment: .center)

            HStack(spacing: 12) {
                legend("GPT", color: VibeColors.gptBlue)
                legend("Claude", color: VibeColors.claudeOrange)
                Spacer()
            }
        }
        .padding(13)
        .solidPanel(cornerRadius: 24)
    }

    private func legend(_ text: String, color: Color) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(color.opacity(0.78))
                .frame(width: 10, height: 10)
            Text(text)
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundStyle(VibeColors.muted)
        }
    }

}

private struct ContributionCell: View {
    let cell: MonthCellDescriptor
    let index: Int
    @State private var isHovering = false

    var body: some View {
        RoundedRectangle(cornerRadius: 4, style: .continuous)
            .fill(fillColor)
            .frame(
                width: CGFloat(VibeRadarLayout.recentUsageCellSize),
                height: CGFloat(VibeRadarLayout.recentUsageCellSize)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .stroke(isHovering ? VibeColors.ink.opacity(0.46) : VibeColors.cellStroke, lineWidth: isHovering ? 1.4 : 1)
            }
            .overlay(alignment: .topLeading) {
                if let marker = cell.monthMarkerText {
                    Text(marker)
                        .font(.system(size: 6, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(monthMarkerColor)
                        .padding(.leading, 2)
                        .padding(.top, 1)
                }
            }
            .overlay(alignment: .top) {
                if isHovering {
                    CalendarCellTooltip(cell: cell)
                        .offset(x: tooltipHorizontalOffset, y: -34)
                        .transition(.scale(scale: 0.92).combined(with: .opacity))
                }
            }
            .scaleEffect(isHovering ? 1.28 : 1)
            .zIndex(isHovering ? 20 : 0)
            .onHover { isHovering = $0 }
            .animation(.spring(response: 0.24, dampingFraction: 0.72), value: isHovering)
            .help("\(TokenFormatter.chineseCompact(cell.row.totalTokens)) token")
    }

    private var fillColor: Color {
        switch cell.dominantProvider {
        case .gptCodex:
            return VibeColors.gptBlue.opacity(opacity)
        case .claudeCode:
            return VibeColors.claudeOrange.opacity(opacity)
        case .none:
            return VibeColors.emptyCell
        }
    }

    private var opacity: Double {
        0.14 + min(max(cell.intensity, 0), 1) * 0.78
    }

    private var monthMarkerColor: Color {
        cell.dominantProvider == .none ? VibeColors.muted.opacity(0.70) : .white.opacity(0.92)
    }

    private var tooltipHorizontalOffset: CGFloat {
        let column = index % VibeRadarLayout.recentUsageColumns
        return CGFloat(
            CalendarTooltipPosition.horizontalOffset(
                column: column,
                columns: VibeRadarLayout.recentUsageColumns,
                cellWidth: VibeRadarLayout.recentUsageCellSize,
                spacing: VibeRadarLayout.recentUsageCellSpacing,
                tooltipWidth: VibeRadarLayout.calendarTooltipWidth,
                horizontalMargin: VibeRadarLayout.calendarTooltipMargin
            )
        )
    }
}

private struct CalendarCellTooltip: View {
    let cell: MonthCellDescriptor

    var body: some View {
        Text("\(TokenFormatter.chineseCompact(cell.row.totalTokens)) token")
            .font(.system(size: 11, weight: .bold, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(.white)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
        .frame(width: CGFloat(VibeRadarLayout.calendarTooltipWidth), height: 28)
        .background(.black.opacity(0.84), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .shadow(color: .black.opacity(0.18), radius: 10, y: 5)
        .allowsHitTesting(false)
    }
}

private struct PopoverResizeHandle: View {
    @Binding var height: Double
    @State private var startHeight: Double?
    @State private var startMouseY: CGFloat?
    @State private var isHovering = false

    var body: some View {
        VStack {
            Spacer()
            Rectangle()
                .fill(.clear)
                .frame(height: 14)
                .overlay(alignment: .bottom) {
                    Capsule()
                        .fill(isHovering ? VibeColors.ink.opacity(0.20) : VibeColors.ink.opacity(0.10))
                        .frame(width: 44, height: 4)
                        .padding(.bottom, 3)
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            let currentMouseY = NSEvent.mouseLocation.y
                            if startHeight == nil {
                                startHeight = height
                                startMouseY = currentMouseY
                            }

                            let delta = Double((startMouseY ?? currentMouseY) - currentMouseY)
                            var transaction = Transaction()
                            transaction.disablesAnimations = true
                            withTransaction(transaction) {
                                height = clamped((startHeight ?? height) + delta)
                            }
                        }
                        .onEnded { _ in
                            height = clamped(height)
                            startHeight = nil
                            startMouseY = nil
                        }
                )
                .onHover { isHovering = $0 }
        }
    }

    private func clamped(_ value: Double) -> Double {
        min(
            max(value, Double(VibeRadarLayout.minimumPopoverHeight)),
            Double(VibeRadarLayout.maximumPopoverHeight)
        )
    }
}

private struct SolidPill: View {
    let text: String
    let tint: Color

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold, design: .rounded))
            .foregroundStyle(.white)
            .lineLimit(1)
            .padding(.horizontal, 11)
            .frame(height: 27)
            .background(tint, in: Capsule())
            .shadow(color: .black.opacity(0.12), radius: 6, y: 3)
    }
}

private struct DateCapsule: View {
    let date: String

    var body: some View {
        HStack(spacing: 0) {
            Text(monthText)
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 8)
                .frame(height: 27)
                .background(.black.opacity(0.78))

            Text(dayText)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(VibeColors.ink)
                .padding(.horizontal, 9)
                .frame(height: 27)
                .background(.white)
        }
        .clipShape(Capsule())
        .shadow(color: .black.opacity(0.14), radius: 7, y: 3)
    }

    private var monthText: String {
        let parts = date.split(separator: "-")
        guard parts.count >= 2, let month = Int(parts[1]) else { return "--" }
        return String(format: "%02d", month)
    }

    private var dayText: String {
        let parts = date.split(separator: "-")
        guard parts.count >= 3, let day = Int(parts[2]) else { return "--" }
        return String(format: "%02d", day)
    }
}

private struct IconButton: View {
    let systemName: String
    let help: String
    let action: () -> Void
    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 13, weight: .semibold))
                .frame(width: 30, height: 30)
        }
        .buttonStyle(TactileButtonStyle())
        .foregroundStyle(isHovering ? VibeColors.ink : VibeColors.muted)
        .background(isHovering ? VibeColors.softSurface : .white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(isHovering ? VibeColors.ink.opacity(0.08) : .white.opacity(0.92), lineWidth: 1)
        }
        .shadow(color: .black.opacity(isHovering ? 0.12 : 0.08), radius: isHovering ? 14 : 10, y: isHovering ? 7 : 5)
        .onHover { isHovering = $0 }
        .animation(.easeOut(duration: 0.16), value: isHovering)
        .help(help)
    }
}

private struct TactileButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.spring(response: 0.22, dampingFraction: 0.76), value: configuration.isPressed)
    }
}

private struct VibeBackground: View {
    var body: some View {
        LinearGradient(
            colors: [
                Color(red: 0.955, green: 0.955, blue: 0.94),
                Color(red: 0.925, green: 0.94, blue: 0.925)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()
    }
}

enum VibeColors {
    static let ink = Color(red: 0.09, green: 0.10, blue: 0.10)
    static let muted = Color(red: 0.43, green: 0.45, blue: 0.45)
    static let gptBlue = Color(red: 0.07, green: 0.45, blue: 0.94)
    static let claudeOrange = Color(red: 0.80, green: 0.39, blue: 0.19)
    static let goalGreen = Color(red: 0.52, green: 0.76, blue: 0.34)
    static let softSurface = Color(red: 0.952, green: 0.954, blue: 0.944)
    static let track = Color.black.opacity(0.075)
    static let cellStroke = Color.white.opacity(0.78)
    static let emptyCell = Color.black.opacity(0.055)
    static let logoShadow = Color.black.opacity(0.12)
}

private struct SolidPanelModifier: ViewModifier {
    let cornerRadius: CGFloat

    func body(content: Content) -> some View {
        content
            .background(.white, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(.white.opacity(0.92), lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.085), radius: 18, y: 10)
    }
}

private extension View {
    func solidPanel(cornerRadius: CGFloat) -> some View {
        modifier(SolidPanelModifier(cornerRadius: cornerRadius))
    }
}

private extension MonthCellDescriptor {
    var dayText: String {
        guard let day = row.date.split(separator: "-").last else { return "" }
        return "\(Int(day) ?? 0)"
    }

    var monthMarkerText: String? {
        let parts = row.date.split(separator: "-")
        guard parts.count == 3,
              Int(parts[2]) == 1,
              let month = Int(parts[1])
        else {
            return nil
        }

        return "\(month)"
    }
}
