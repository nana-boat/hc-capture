import SwiftUI

// MARK: - HyperChat shell: the consumer-facing app around HC Capture.
//
// Several look options, switchable from More > Change theme. Soft Sage is the default.
// Everything on these screens is either a real number HC Capture actually measured, or an
// honest "not built yet" note -- there is no blood pressure number anywhere, because that
// calculation has never been built (and is still being researched). HC Capture itself
// (ContentView, in HCCaptureApp.swift) is UNCHANGED and only reachable from More >
// "hc_capture -- test mode", as the plain lab instrument it already is.
//
// Font note: a serif look (Editorial Ivory) uses the system serif (New York); the others use
// the system sans. No custom font files are bundled into this app.

enum AppTheme: String, CaseIterable, Identifiable {
    case midnightClinical, pureWhiteLab, softSage, graphiteOrange, editorialIvory
    var id: String { rawValue }

    static let defaultTheme: AppTheme = .softSage

    var title: String {
        switch self {
        case .midnightClinical: return "Midnight Clinical"
        case .pureWhiteLab: return "Pure White Lab"
        case .softSage: return "Soft Sage"
        case .graphiteOrange: return "Graphite + Orange"
        case .editorialIvory: return "Editorial Ivory"
        }
    }

    var subtitle: String {
        switch self {
        case .midnightClinical: return "Navy and cyan — calm, clinical"
        case .pureWhiteLab: return "White with a red accent — sharp, modern"
        case .softSage: return "Off-white and green — calm, human"
        case .graphiteOrange: return "Dark grey and orange — bold, confident"
        case .editorialIvory: return "Cream and crimson — editorial, serif"
        }
    }

    var isDark: Bool { self == .midnightClinical || self == .graphiteOrange }
    var usesSerif: Bool { self == .editorialIvory }

    var bg: Color {
        switch self {
        case .midnightClinical: return Color(red: 0x0a / 255.0, green: 0x11 / 255.0, blue: 0x28 / 255.0)
        case .pureWhiteLab: return Color(red: 0xfa / 255.0, green: 0xfa / 255.0, blue: 0xfa / 255.0)
        case .softSage: return Color(red: 0xf3 / 255.0, green: 0xf0 / 255.0, blue: 0xe8 / 255.0)
        case .graphiteOrange: return Color(red: 0x1c / 255.0, green: 0x1c / 255.0, blue: 0x1e / 255.0)
        case .editorialIvory: return Color(red: 0xf6 / 255.0, green: 0xef / 255.0, blue: 0xe4 / 255.0)
        }
    }
    var bg2: Color {
        switch self {
        case .midnightClinical: return Color(red: 0x12 / 255.0, green: 0x20 / 255.0, blue: 0x47 / 255.0)
        case .pureWhiteLab: return Color(red: 0xff / 255.0, green: 0xff / 255.0, blue: 0xff / 255.0)
        case .softSage: return Color(red: 0xe7 / 255.0, green: 0xe2 / 255.0, blue: 0xd4 / 255.0)
        case .graphiteOrange: return Color(red: 0x24 / 255.0, green: 0x24 / 255.0, blue: 0x26 / 255.0)
        case .editorialIvory: return Color(red: 0xef / 255.0, green: 0xe4 / 255.0, blue: 0xd0 / 255.0)
        }
    }
    var bg3: Color {
        switch self {
        case .midnightClinical: return Color(red: 0x1a / 255.0, green: 0x2a / 255.0, blue: 0x52 / 255.0)
        case .pureWhiteLab: return Color(red: 0xf0 / 255.0, green: 0xf0 / 255.0, blue: 0xf0 / 255.0)
        case .softSage: return Color(red: 0xdd / 255.0, green: 0xd7 / 255.0, blue: 0xc5 / 255.0)
        case .graphiteOrange: return Color(red: 0x2c / 255.0, green: 0x2c / 255.0, blue: 0x2e / 255.0)
        case .editorialIvory: return Color(red: 0xe6 / 255.0, green: 0xd8 / 255.0, blue: 0xbd / 255.0)
        }
    }
    var text: Color {
        switch self {
        case .midnightClinical: return Color(red: 0xe8 / 255.0, green: 0xf1 / 255.0, blue: 0xff / 255.0)
        case .pureWhiteLab: return Color(red: 0x11 / 255.0, green: 0x11 / 255.0, blue: 0x11 / 255.0)
        case .softSage: return Color(red: 0x24 / 255.0, green: 0x40 / 255.0, blue: 0x2f / 255.0)
        case .graphiteOrange: return Color(red: 0xf0 / 255.0, green: 0xf0 / 255.0, blue: 0xf0 / 255.0)
        case .editorialIvory: return Color(red: 0x2a / 255.0, green: 0x1a / 255.0, blue: 0x14 / 255.0)
        }
    }
    var textDim: Color {
        switch self {
        case .midnightClinical: return Color(red: 0xa9 / 255.0, green: 0xc2 / 255.0, blue: 0xe8 / 255.0)
        case .pureWhiteLab: return Color(red: 0x55 / 255.0, green: 0x55 / 255.0, blue: 0x55 / 255.0)
        case .softSage: return Color(red: 0x4f / 255.0, green: 0x60 / 255.0, blue: 0x56 / 255.0)
        case .graphiteOrange: return Color(red: 0xb0 / 255.0, green: 0xb0 / 255.0, blue: 0xb0 / 255.0)
        case .editorialIvory: return Color(red: 0x5a / 255.0, green: 0x43 / 255.0, blue: 0x35 / 255.0)
        }
    }
    var textFaint: Color {
        switch self {
        case .midnightClinical: return Color(red: 0x6f / 255.0, green: 0x84 / 255.0, blue: 0xad / 255.0)
        case .pureWhiteLab: return Color(red: 0x88 / 255.0, green: 0x88 / 255.0, blue: 0x88 / 255.0)
        case .softSage: return Color(red: 0x6e / 255.0, green: 0x7a / 255.0, blue: 0x66 / 255.0)
        case .graphiteOrange: return Color(red: 0x80 / 255.0, green: 0x80 / 255.0, blue: 0x80 / 255.0)
        case .editorialIvory: return Color(red: 0x8a / 255.0, green: 0x6a / 255.0, blue: 0x5a / 255.0)
        }
    }
    var accent: Color {
        switch self {
        case .midnightClinical: return Color(red: 0x5d / 255.0, green: 0xe4 / 255.0, blue: 0xff / 255.0)
        case .pureWhiteLab: return Color(red: 0xd6 / 255.0, green: 0x27 / 255.0, blue: 0x3e / 255.0)
        case .softSage: return Color(red: 0x3a / 255.0, green: 0x5a / 255.0, blue: 0x44 / 255.0)
        case .graphiteOrange: return Color(red: 0xff / 255.0, green: 0x6a / 255.0, blue: 0x1a / 255.0)
        case .editorialIvory: return Color(red: 0x7a / 255.0, green: 0x1f / 255.0, blue: 0x2b / 255.0)
        }
    }
    var accentDim: Color { accent.opacity(0.55) }
    var line: Color { isDark ? Color.white.opacity(0.07) : Color.black.opacity(0.08) }

    func display(_ size: CGFloat, italic: Bool = false) -> Font {
        if usesSerif { return italic ? .system(size: size, design: .serif).italic() : .system(size: size, weight: .medium, design: .serif) }
        return italic ? .system(size: size, design: .default).italic() : .system(size: size, weight: .semibold, design: .default)
    }
    func mono(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }
}

/// Holds the chosen theme and saves it, so it survives relaunch. Shared by every tab.
final class ThemeStore: ObservableObject {
    static let shared = ThemeStore()
    private let key = "hc_app_theme"

    @Published var theme: AppTheme {
        didSet { UserDefaults.standard.set(theme.rawValue, forKey: key) }
    }

    private init() {
        if let raw = UserDefaults.standard.string(forKey: key), let t = AppTheme(rawValue: raw) {
            theme = t
        } else {
            theme = .defaultTheme
        }
    }
}

/// The last chest recording that was analysed, read straight from what's already on disk.
/// Never a blood pressure number -- heart rate and PTT are the only things HC Capture measures.
struct LatestReading {
    let hr: Double?
    let pttMs: Double?
    let good: Bool
    let whenText: String
}

func loadLatestChestReading() -> LatestReading? {
    for url in SessionStore.list() {
        let name = url.lastPathComponent
        guard name.hasSuffix("_chest") else { continue }
        guard let r = Analyzer.loadSaved(url), let g = r.grade else { continue }
        let parts = name.split(separator: "_")
        var when = "a past recording"
        if parts.count >= 2 {
            let t = Array(parts[1])
            if t.count >= 4 { when = "\(t[0])\(t[1]):\(t[2])\(t[3])" }
        }
        return LatestReading(hr: r.hrPpg.isFinite ? r.hrPpg : nil,
                              pttMs: g.pttMedianMs.isFinite ? g.pttMedianMs : nil,
                              good: g.good, whenText: when)
    }
    return nil
}

// MARK: - root

struct RootShell: View {
    @ObservedObject private var themeStore = ThemeStore.shared

    init() {
        let a = UITabBarAppearance()
        a.configureWithOpaqueBackground()
        UITabBar.appearance().standardAppearance = a
        UITabBar.appearance().scrollEdgeAppearance = a
    }

    var body: some View {
        TabView {
            HomeTabView().tabItem { Label("Home", systemImage: "house") }
            HistoryTabView().tabItem { Label("History", systemImage: "clock") }
            InsightsTabView().tabItem { Label("Insights", systemImage: "waveform.path.ecg") }
            RemindersTabView().tabItem { Label("Reminders", systemImage: "bell") }
            MoreTabView().tabItem { Label("More", systemImage: "ellipsis.circle") }
        }
        .tint(themeStore.theme.accent)
        .onAppear { applyTabBarColor(themeStore.theme) }
        .onChange(of: themeStore.theme) { applyTabBarColor($0) }
    }

    private func applyTabBarColor(_ t: AppTheme) {
        let a = UITabBarAppearance()
        a.configureWithOpaqueBackground()
        a.backgroundColor = UIColor(t.bg2)
        UITabBar.appearance().standardAppearance = a
        UITabBar.appearance().scrollEdgeAppearance = a
    }
}

// MARK: - 1. Home

struct HomeTabView: View {
    @ObservedObject private var themeStore = ThemeStore.shared
    @State private var reading: LatestReading?
    @State private var showCapture = false

    var body: some View {
        let t = themeStore.theme
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    HStack(alignment: .lastTextBaseline, spacing: 6) {
                        Text("HyperChat").font(t.display(22)).foregroundColor(t.text)
                        Text("3.0").font(t.mono(10)).foregroundColor(t.accent)
                            .padding(.horizontal, 7).padding(.vertical, 2)
                            .overlay(Capsule().stroke(t.accentDim))
                        Spacer()
                    }
                    Text(reading == nil ? "No reading yet" : "Last signal at \(reading!.whenText)")
                        .font(t.display(13, italic: true)).foregroundColor(t.textDim)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    ZStack {
                        Circle()
                            .fill(RadialGradient(colors: [t.bg3, t.bg2, t.bg], center: .center, startRadius: 4, endRadius: 140))
                            .frame(width: 230, height: 230)
                        Circle().strokeBorder(t.line, lineWidth: 1).frame(width: 230, height: 230)
                        VStack(spacing: 4) {
                            if let r = reading, let hr = r.hr {
                                Text("LATEST PULSE").font(t.mono(9)).foregroundColor(t.textFaint).tracking(2)
                                Text("\(Int(hr.rounded()))").font(t.mono(44, weight: .bold)).foregroundColor(t.text)
                                Text("BPM · \(r.good ? "GOOD SIGNAL" : "WEAK SIGNAL")")
                                    .font(t.mono(10)).foregroundColor(t.accent).tracking(1)
                            } else {
                                Text("NO READING YET").font(t.mono(9)).foregroundColor(t.textFaint).tracking(2)
                                Text("--").font(t.mono(44, weight: .bold)).foregroundColor(t.textDim)
                                Text("TAP MEASURE TO START").font(t.mono(10)).foregroundColor(t.textFaint).tracking(1)
                            }
                        }
                    }

                    Text("HyperChat measures your pulse signal for research. It does not show blood pressure.")
                        .font(.caption).foregroundColor(t.textFaint).multilineTextAlignment(.center)
                        .padding(.horizontal, 10)

                    Button { showCapture = true } label: {
                        Text("MEASURE").font(t.mono(13, weight: .semibold)).tracking(2)
                            .foregroundColor(t.text)
                            .frame(maxWidth: 220).padding(.vertical, 14)
                            .background(t.bg2).overlay(Capsule().stroke(t.accentDim))
                            .clipShape(Capsule())
                    }
                    Text("Opens the same real capture screen as More ▸ hc_capture — a streamlined one-tap flow hasn't been built yet.")
                        .font(.caption2).foregroundColor(t.textFaint).multilineTextAlignment(.center)
                        .padding(.horizontal, 20)
                }
                .padding(20)
            }
            .background(t.bg.ignoresSafeArea())
            .navigationBarHidden(true)
        }
        .onAppear { reading = loadLatestChestReading() }
        .fullScreenCover(isPresented: $showCapture) { ContentView() }
    }
}

// MARK: - 2. History

struct HistoryTabView: View {
    @ObservedObject private var themeStore = ThemeStore.shared
    @State private var items: [RecordingItem] = []

    var body: some View {
        let t = themeStore.theme
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if items.isEmpty {
                        Text("No recordings yet")
                            .font(t.display(14, italic: true)).foregroundColor(t.textDim)
                            .frame(maxWidth: .infinity, alignment: .center).padding(.top, 60)
                    }
                    ForEach(items) { it in
                        HStack {
                            Text(it.title).font(t.mono(13)).foregroundColor(t.text).lineLimit(1)
                            Spacer()
                            Text(it.chip.0).font(t.mono(10))
                                .foregroundColor(it.chip.1 == .good ? t.accent : t.textDim)
                        }
                        .padding(.vertical, 12)
                        Divider().background(t.line)
                    }
                }
                .padding(20)
            }
            .background(t.bg.ignoresSafeArea())
            .navigationTitle("History")
        }
        .onAppear { reload() }
    }

    private func reload() {
        items = SessionStore.list().prefix(40).map { RecordingItem(url: $0, result: Analyzer.loadSaved($0)) }
    }
}

// MARK: - 3. Insights (honest: not built)

struct InsightsTabView: View {
    @ObservedObject private var themeStore = ThemeStore.shared
    var body: some View {
        let t = themeStore.theme
        NavigationStack {
            VStack(spacing: 14) {
                Image(systemName: "chart.xyaxis.line").font(.system(size: 30)).foregroundColor(t.textFaint)
                Text("Insights aren't built yet").font(t.display(15, italic: true)).foregroundColor(t.textDim)
                Text("This will show trends across your recordings once that feature exists.")
                    .font(.caption).foregroundColor(t.textFaint).multilineTextAlignment(.center)
                    .padding(.horizontal, 40)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(t.bg.ignoresSafeArea())
            .navigationTitle("Insights")
        }
    }
}

// MARK: - 4. Reminders -- real local notifications, implemented in Reminders.swift

// MARK: - 5. More (HC Capture lives here, as the dev/test tool it is)

struct MoreRow: View {
    let t: AppTheme
    let icon: String
    let title: String
    let note: String
    var body: some View {
        HStack {
            Image(systemName: icon).foregroundColor(t.textDim).frame(width: 20)
            Text(title).font(t.mono(13)).foregroundColor(t.text)
            Spacer()
            Text(note).font(.caption2).foregroundColor(t.textFaint)
        }
        .padding(.vertical, 13)
    }
}

struct MoreTabView: View {
    @ObservedObject private var themeStore = ThemeStore.shared
    @State private var showDev = false

    var body: some View {
        let t = themeStore.theme
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    MoreRow(t: t, icon: "person", title: "Profile", note: "Not built yet")
                    Divider().background(t.line)
                    MoreRow(t: t, icon: "bell", title: "Notifications", note: "Not built yet")
                    Divider().background(t.line)
                    MoreRow(t: t, icon: "shield", title: "Data & Privacy", note: "Not built yet")
                    Divider().background(t.line)
                    MoreRow(t: t, icon: "doc.text", title: "Export Reports", note: "Use test mode for now")
                    Divider().background(t.line)
                    NavigationLink(destination: ThemePickerView()) {
                        MoreRow(t: t, icon: "paintpalette", title: "Change theme", note: t.title)
                    }
                    Divider().background(t.line)
                    MoreRow(t: t, icon: "info.circle", title: "About", note: "v\(AppInfo.version)")

                    Text("DEVELOPER").font(t.mono(9)).foregroundColor(t.textFaint).tracking(2)
                        .padding(.top, 22).padding(.bottom, 6)

                    Button { showDev = true } label: {
                        HStack {
                            Image(systemName: "waveform.path.ecg").foregroundColor(t.textDim)
                            Text("hc_capture — test mode").font(t.mono(12)).foregroundColor(t.text)
                            Spacer()
                            Text("DEV").font(t.mono(8)).foregroundColor(t.accent)
                                .padding(.horizontal, 5).padding(.vertical, 1)
                                .overlay(Capsule().stroke(t.accentDim))
                            Image(systemName: "chevron.right").font(.caption2).foregroundColor(t.textFaint)
                        }
                        .padding(.vertical, 13).padding(.horizontal, 14)
                        .background(t.bg2)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                }
                .padding(.horizontal, 20).padding(.top, 10)
            }
            .background(t.bg.ignoresSafeArea())
            .navigationTitle("More")
        }
        .fullScreenCover(isPresented: $showDev) { ContentView() }
    }
}

// MARK: - theme picker

struct ThemeSwatch: View {
    let theme: AppTheme
    let selected: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(theme.title).font(.caption.weight(.semibold)).foregroundColor(theme.accent)
                Spacer()
                if selected { Image(systemName: "checkmark.circle.fill").foregroundColor(theme.accent) }
            }
            .padding(10)
            .background(theme.bg2)

            VStack(spacing: 4) {
                Text("72").font(theme.mono(26, weight: .bold)).foregroundColor(theme.text)
                Text("BPM · GOOD SIGNAL").font(theme.mono(8)).foregroundColor(theme.accent).tracking(1)
                Text("MEASURE").font(theme.mono(8, weight: .semibold)).tracking(1)
                    .foregroundColor(theme.text)
                    .padding(.horizontal, 12).padding(.vertical, 5)
                    .overlay(Capsule().stroke(theme.accentDim)).clipShape(Capsule())
                    .padding(.top, 6)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
            .background(theme.bg)

            Text(theme.subtitle).font(.caption2).foregroundColor(theme.textFaint)
                .padding(10).frame(maxWidth: .infinity, alignment: .leading)
                .background(theme.bg2)
        }
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(selected ? theme.accent : theme.line, lineWidth: selected ? 2 : 1))
    }
}

struct ThemePickerView: View {
    @ObservedObject private var themeStore = ThemeStore.shared

    var body: some View {
        let t = themeStore.theme
        ScrollView {
            VStack(spacing: 14) {
                ForEach(AppTheme.allCases) { theme in
                    Button { themeStore.theme = theme } label: {
                        ThemeSwatch(theme: theme, selected: theme == themeStore.theme)
                    }
                }
            }
            .padding(16)
        }
        .background(t.bg.ignoresSafeArea())
        .navigationTitle("Change theme")
        .navigationBarTitleDisplayMode(.inline)
    }
}
