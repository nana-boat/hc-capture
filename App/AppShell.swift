import SwiftUI

// MARK: - HyperChat shell: the consumer-facing app around HC Capture.
//
// One look: "HyperChat Purple". A Dark Mode switch (More > Dark Mode) swaps it to a dark palette;
// everything else about the look (layout, type, spacing) stays the same in both.
// Everything shown is either a real number HC Capture measured, or an honest "later" note.
// There is NO blood pressure number anywhere: that calculation (cuff calibration) is not built yet.
// Where it will go, the screens say "Needs calibration".
// HC Capture's own screens (ContentView in HCCaptureApp.swift) are only reachable from
// More > "hc_capture - test mode".

func hexColor(_ v: UInt32) -> Color {
    Color(red: Double((v >> 16) & 0xff) / 255.0,
          green: Double((v >> 8) & 0xff) / 255.0,
          blue: Double(v & 0xff) / 255.0)
}

enum ShellLayout { case cards, dial }

struct Palette {
    let bg: Color
    let bg2: Color
    let bg3: Color
    let text: Color
    let textDim: Color
    let textFaint: Color
    let accent: Color
}

enum AppTheme: String, CaseIterable, Identifiable {
    case hyperPurple
    var id: String { rawValue }

    static let defaultTheme: AppTheme = .hyperPurple

    var title: String { "HyperChat Purple" }
    var subtitle: String { isDark ? "Dark mode" : "Light mode" }

    var layout: ShellLayout { .cards }
    /// Driven by the Dark Mode switch in More, not by which case this is (there's only one case).
    var isDark: Bool { ThemeStore.shared.darkModeOn }
    var usesSerif: Bool { false }

    var palette: Palette {
        if isDark {
            // Dark variant of the same purple: deep purple-black background, lighter purple accent
            // so it still has enough contrast to read as a button/highlight on a dark page.
            return Palette(bg: hexColor(0x16122B), bg2: hexColor(0x201A3D), bg3: hexColor(0x2A2250),
                           text: hexColor(0xEDE9FB), textDim: hexColor(0xB8AFE0), textFaint: hexColor(0x8A80B8),
                           accent: hexColor(0x9B7CF0))
        }
        return Palette(bg: hexColor(0xF1EDFC), bg2: hexColor(0xFFFFFF), bg3: hexColor(0xE7E0FA),
                       text: hexColor(0x1F1B3B), textDim: hexColor(0x5A5679), textFaint: hexColor(0x8E8AA8),
                       accent: hexColor(0x5B2EC2))
    }

    var bg: Color { palette.bg }
    var bg2: Color { palette.bg2 }
    var bg3: Color { palette.bg3 }
    var text: Color { palette.text }
    var textDim: Color { palette.textDim }
    var textFaint: Color { palette.textFaint }
    var accent: Color { palette.accent }
    var accentDim: Color { accent.opacity(0.55) }
    var onAccent: Color { isDark ? hexColor(0x16122B) : Color.white }
    var line: Color { isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.07) }
    var good: Color { hexColor(0x1F9D55) }
    var warn: Color { hexColor(0xD97706) }
    var soft: Color { accent.opacity(isDark ? 0.20 : 0.10) }

    func heading(_ size: CGFloat) -> Font {
        layout == .cards ? Font.system(size: size, weight: .bold, design: .rounded) : display(size)
    }
    func display(_ size: CGFloat, italic: Bool = false) -> Font {
        if usesSerif { return italic ? Font.system(size: size, design: .serif).italic() : Font.system(size: size, weight: .medium, design: .serif) }
        return italic ? Font.system(size: size, design: .default).italic() : Font.system(size: size, weight: .semibold, design: .default)
    }
    func mono(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        Font.system(size: size, weight: weight, design: .monospaced)
    }
}

/// Holds the theme and the Dark Mode switch, and saves both so they survive relaunch. Shared by every tab.
final class ThemeStore: ObservableObject {
    static let shared = ThemeStore()
    private let key = "hc_app_theme_v2"
    private let darkKey = "hc_dark_mode_v1"

    @Published var theme: AppTheme {
        didSet { UserDefaults.standard.set(theme.rawValue, forKey: key) }
    }
    @Published var darkModeOn: Bool {
        didSet { UserDefaults.standard.set(darkModeOn, forKey: darkKey) }
    }

    private init() {
        if let raw = UserDefaults.standard.string(forKey: key), let t = AppTheme(rawValue: raw) {
            theme = t
        } else {
            theme = .defaultTheme
        }
        darkModeOn = UserDefaults.standard.bool(forKey: darkKey)
    }
}

// MARK: - root

struct RootShell: View {
    @ObservedObject private var themeStore = ThemeStore.shared
    @ObservedObject private var peopleStore = PeopleStore.shared
    @AppStorage("hc_seen_welcome_v1") private var seenWelcome = false
    @State private var tab = 0

    var body: some View {
        let t = themeStore.theme
        Group {
            if !seenWelcome {
                WelcomeView(onStart: { seenWelcome = true })
            } else if peopleStore.people.isEmpty {
                AddPersonView(isFirstPerson: true)
            } else {
                TabView(selection: $tab) {
                    HomeTabView(tab: $tab)
                        .toolbarBackground(t.bg2, for: .tabBar)
                        .toolbarBackground(.visible, for: .tabBar)
                        .tabItem { Label("Home", systemImage: "house") }.tag(0)
                    HistoryTabView()
                        .toolbarBackground(t.bg2, for: .tabBar)
                        .toolbarBackground(.visible, for: .tabBar)
                        .tabItem { Label("History", systemImage: "clock") }.tag(1)
                    InsightsTabView()
                        .toolbarBackground(t.bg2, for: .tabBar)
                        .toolbarBackground(.visible, for: .tabBar)
                        .tabItem { Label("Insights", systemImage: "chart.line.uptrend.xyaxis") }.tag(2)
                    RemindersTabView()
                        .toolbarBackground(t.bg2, for: .tabBar)
                        .toolbarBackground(.visible, for: .tabBar)
                        .tabItem { Label("Reminders", systemImage: "bell") }.tag(3)
                    MoreTabView()
                        .toolbarBackground(t.bg2, for: .tabBar)
                        .toolbarBackground(.visible, for: .tabBar)
                        .tabItem { Label("More", systemImage: "ellipsis.circle") }.tag(4)
                }
            }
        }
        .tint(t.accent)
        .preferredColorScheme(t.isDark ? .dark : .light)
    }
}

// MARK: - welcome (first launch only; there are no accounts, so no log-in)

struct EcgLine: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let pts: [(CGFloat, CGFloat)] = [(0, 0.5), (0.22, 0.5), (0.30, 0.42), (0.38, 0.5), (0.46, 0.5),
                                         (0.52, 0.9), (0.60, 0.05), (0.68, 0.75), (0.74, 0.5), (0.84, 0.5),
                                         (0.90, 0.38), (0.96, 0.5), (1.0, 0.5)]
        for (i, pt) in pts.enumerated() {
            let q = CGPoint(x: r.minX + r.width * pt.0, y: r.minY + r.height * pt.1)
            if i == 0 { p.move(to: q) } else { p.addLine(to: q) }
        }
        return p
    }
}

struct WelcomeView: View {
    @ObservedObject private var themeStore = ThemeStore.shared
    let onStart: () -> Void

    var body: some View {
        let t = themeStore.theme
        ZStack {
            t.bg.ignoresSafeArea()
            VStack(spacing: 20) {
                Spacer()
                ZStack {
                    RoundedRectangle(cornerRadius: 30, style: .continuous).fill(t.accent).frame(width: 112, height: 112)
                    EcgLine().stroke(t.onAccent, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
                        .frame(width: 72, height: 42)
                }
                VStack(spacing: 6) {
                    Text("HyperChat 3.0").font(t.heading(32)).foregroundColor(t.text)
                    Text("Monitor. Understand. Take Control.")
                        .font(.subheadline.weight(.medium)).foregroundColor(t.text)
                    Text("Smart BP monitoring.")
                        .font(.caption.weight(.medium)).foregroundColor(t.accent)
                }
                Spacer()
                EcgLine().stroke(t.accent.opacity(0.25), lineWidth: 2).frame(height: 60).padding(.horizontal, 16)
                Button(action: onStart) {
                    HStack(spacing: 8) {
                        Text("Get Started")
                        Image(systemName: "arrow.right")
                    }
                    .font(.headline).foregroundColor(t.onAccent)
                    .frame(maxWidth: .infinity).padding(.vertical, 16)
                    .background(t.accent).clipShape(Capsule())
                }
            }
            .padding(24)
        }
    }
}

// MARK: - 1. Home

struct HomeTabView: View {
    @ObservedObject private var themeStore = ThemeStore.shared
    @ObservedObject private var peopleStore = PeopleStore.shared
    @Binding var tab: Int
    @State private var readings: [ReadingPoint] = []
    @State private var showMeasure = false

    var body: some View {
        let t = themeStore.theme
        NavigationStack {
            Group {
                if t.layout == .cards {
                    CardsHome(t: t, readings: readings, tab: $tab, showMeasure: $showMeasure)
                } else {
                    DialHome(t: t, latest: readings.first, showMeasure: $showMeasure)
                }
            }
            .background(t.bg.ignoresSafeArea())
            .navigationBarHidden(true)
        }
        .onAppear { refresh() }
        .onChange(of: peopleStore.activeID) { _ in refresh() }
        .fullScreenCover(isPresented: $showMeasure, onDismiss: { refresh() }) {
            MeasureFlowView()
        }
    }

    private func refresh() {
        Task {
            let person = PeopleStore.shared.activeID
            let r = await Task.detached(priority: .userInitiated) { loadReadings(limit: 60, person: person) }.value
            readings = r
        }
    }
}

struct QuickTile: View {
    let t: AppTheme
    let icon: String
    let label: String
    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: icon).font(.system(size: 20)).foregroundColor(t.accent)
            Text(label).font(.caption2.weight(.medium)).foregroundColor(t.textDim)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 12)
        .background(t.bg2)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(t.line, lineWidth: 1))
    }
}

struct CardsHome: View {
    let t: AppTheme
    @ObservedObject private var peopleStore = PeopleStore.shared
    let readings: [ReadingPoint]
    @Binding var tab: Int
    @Binding var showMeasure: Bool

    private var greeting: String {
        let h = Calendar.current.component(.hour, from: Date())
        let base = h < 12 ? "Good morning" : (h < 18 ? "Good afternoon" : "Good evening")
        guard let name = peopleStore.active?.name, !name.isEmpty else { return base }
        return "\(base), \(name)!"
    }

    var body: some View {
        let latest = readings.first
        let days = dayBuckets(readings, days: 7)
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(greeting).font(.system(size: 28, weight: .bold, design: .rounded)).foregroundColor(t.text)
                    Text("Let's keep your heart healthy today.").font(.subheadline).foregroundColor(t.textDim)
                }

                // Blood pressure: placeholder until cuff calibration is built.
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Blood pressure").font(.subheadline.weight(.semibold)).foregroundColor(t.text)
                        Spacer()
                        StatusChip(text: "Needs calibration", color: t.warn)
                    }
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("-- / --").font(.system(size: 40, weight: .bold, design: .rounded)).foregroundColor(t.textFaint)
                        Text("mmHg").font(.caption).foregroundColor(t.textFaint)
                    }
                    Text("Blood pressure estimates arrive in a later update, after you calibrate with a cuff.")
                        .font(.caption).foregroundColor(t.textDim)
                }
                .shellCard(t)

                // Latest pulse: real data.
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Latest pulse").font(.subheadline.weight(.semibold)).foregroundColor(t.text)
                        Spacer()
                        if let l = latest {
                            StatusChip(text: l.good ? "Good signal" : "Weak signal", color: l.good ? t.good : t.warn)
                        }
                    }
                    if let l = latest, let hr = l.hr {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text("\(Int(hr.rounded()))").font(.system(size: 44, weight: .bold, design: .rounded)).foregroundColor(t.text)
                            Text("bpm").font(.subheadline).foregroundColor(t.textDim)
                        }
                        Text("Last updated \(l.date.formatted(date: .abbreviated, time: .shortened))")
                            .font(.caption).foregroundColor(t.textFaint)
                        if let p = l.pttMs {
                            Text("Pulse transit time \(Int(p.rounded())) ms").font(.caption).foregroundColor(t.textDim)
                        }
                    } else {
                        Text("No reading yet").font(.title3.weight(.semibold)).foregroundColor(t.textDim)
                        Text("Tap Measure to take your first one.").font(.caption).foregroundColor(t.textFaint)
                    }
                }
                .shellCard(t)

                VStack(alignment: .leading, spacing: 10) {
                    Text("Pulse trend (last 7 days)").font(.subheadline.weight(.semibold)).foregroundColor(t.text)
                    if days.contains(where: { $0.hr != nil }) {
                        TrendLine(values: days.map { $0.hr }, color: t.accent, grid: t.line).frame(height: 110)
                        DayLabels(labels: days.map { $0.label }, color: t.textFaint)
                    } else {
                        Text("Take a few measurements to see your trend.").font(.caption).foregroundColor(t.textFaint)
                    }
                }
                .shellCard(t)

                Button { showMeasure = true } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "waveform.path.ecg")
                        Text("Measure")
                    }
                    .font(.headline).foregroundColor(t.onAccent)
                    .frame(maxWidth: .infinity).padding(.vertical, 16)
                    .background(t.accent).clipShape(Capsule())
                }
            }
            .padding(20)
        }
    }
}

/// The earlier look (dial). Used by the five older themes.
struct DialHome: View {
    let t: AppTheme
    let latest: ReadingPoint?
    @Binding var showMeasure: Bool

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                HStack(alignment: .lastTextBaseline, spacing: 6) {
                    Text("HyperChat").font(t.display(22)).foregroundColor(t.text)
                    Text("3.0").font(t.mono(10)).foregroundColor(t.accent)
                        .padding(.horizontal, 7).padding(.vertical, 2)
                        .overlay(Capsule().stroke(t.accentDim))
                    Spacer()
                }
                Text(latest == nil ? "No reading yet" : "Last signal \(latest!.date.formatted(date: .abbreviated, time: .shortened))")
                    .font(t.display(13, italic: true)).foregroundColor(t.textDim)
                    .frame(maxWidth: .infinity, alignment: .leading)

                ZStack {
                    Circle()
                        .fill(RadialGradient(colors: [t.bg3, t.bg2, t.bg], center: .center, startRadius: 4, endRadius: 140))
                        .frame(width: 230, height: 230)
                    Circle().strokeBorder(t.line, lineWidth: 1).frame(width: 230, height: 230)
                    VStack(spacing: 4) {
                        if let r = latest, let hr = r.hr {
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

                Text("Blood pressure: needs calibration (coming in a later update).")
                    .font(.caption).foregroundColor(t.textFaint).multilineTextAlignment(.center)
                    .padding(.horizontal, 10)

                Button { showMeasure = true } label: {
                    Text("MEASURE").font(t.mono(13, weight: .semibold)).tracking(2)
                        .foregroundColor(t.text)
                        .frame(maxWidth: 220).padding(.vertical, 14)
                        .background(t.bg2).overlay(Capsule().stroke(t.accentDim))
                        .clipShape(Capsule())
                }
            }
            .padding(20)
        }
    }
}

// MARK: - 5. More

struct ShareTarget: Identifiable {
    let url: URL
    var id: URL { url }
}

struct MoreRow: View {
    let t: AppTheme
    let icon: String
    let title: String
    let note: String
    var chevron = false
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon).foregroundColor(t.accent).frame(width: 22)
            Text(title).font(.callout).foregroundColor(t.text)
            Spacer()
            Text(note).font(.caption).foregroundColor(t.textFaint)
            if chevron { Image(systemName: "chevron.right").font(.caption2).foregroundColor(t.textFaint) }
        }
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }
}

struct MoreTabView: View {
    @ObservedObject private var themeStore = ThemeStore.shared
    @ObservedObject private var peopleStore = PeopleStore.shared
    @State private var showDev = false
    @State private var shareTarget: ShareTarget?
    @State private var zipping = false
    @State private var showResearchCollection = false

    var body: some View {
        let t = themeStore.theme
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(spacing: 0) {
                        NavigationLink(destination: PeopleListView()) {
                            MoreRow(t: t, icon: "person", title: "People", note: peopleStore.active?.name ?? "Add person", chevron: true)
                        }.buttonStyle(.plain)
                        Divider().background(t.line)
                        MoreRow(t: t, icon: "drop", title: "Blood pressure calibration", note: "Coming later")
                        Divider().background(t.line)
                        BPModelModeRow()
                        Divider().background(t.line)
                        NavigationLink(destination: ReportsView()) {
                            MoreRow(t: t, icon: "doc.text", title: "Reports", note: "", chevron: true)
                        }.buttonStyle(.plain)
                        Divider().background(t.line)
                        HStack(spacing: 12) {
                            Image(systemName: "moon.stars").foregroundColor(t.accent).frame(width: 22)
                            Text("Dark Mode").font(.callout).foregroundColor(t.text)
                            Spacer()
                            Toggle("", isOn: $themeStore.darkModeOn).labelsHidden().tint(t.accent)
                        }
                        .padding(.vertical, 12)
                        Divider().background(t.line)
                        NavigationLink(destination: PrivacyView()) {
                            MoreRow(t: t, icon: "lock.shield", title: "Data & Privacy", note: "", chevron: true)
                        }.buttonStyle(.plain)
                        Divider().background(t.line)
                        Button { shareAllRecordings() } label: {
                            MoreRow(t: t, icon: "square.and.arrow.up", title: "Share all recordings",
                                    note: zipping ? "Preparing…" : "", chevron: true)
                        }.buttonStyle(.plain)
                        Divider().background(t.line)
                        MoreRow(t: t, icon: "info.circle", title: "About", note: "v\(AppInfo.version)")
                    }
                    .shellCard(t, padding: 14)

                    Text("Research prototype. Not a medical device.")
                        .font(.caption).foregroundColor(t.textFaint).padding(.horizontal, 4)

                    Text("DEVELOPER").font(t.mono(10)).foregroundColor(t.textFaint).tracking(2).padding(.leading, 4)
                    Button { showDev = true } label: {
                        HStack {
                            Image(systemName: "waveform.path.ecg").foregroundColor(t.accent)
                            Text("hc_capture · test mode").font(t.mono(12)).foregroundColor(t.text)
                            Spacer()
                            Text("DEV").font(t.mono(9)).foregroundColor(t.accent)
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .overlay(Capsule().stroke(t.accentDim))
                            Image(systemName: "chevron.right").font(.caption2).foregroundColor(t.textFaint)
                        }
                        .shellCard(t, padding: 14)
                    }
                    .buttonStyle(.plain)

                    Button { showResearchCollection = true } label: {
                        HStack {
                            Image(systemName: "person.3.sequence").foregroundColor(t.accent)
                            Text("Research data collection").font(t.mono(12)).foregroundColor(t.text)
                            Spacer()
                            Text("DEV").font(t.mono(9)).foregroundColor(t.accent)
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .overlay(Capsule().stroke(t.accentDim))
                            Image(systemName: "chevron.right").font(.caption2).foregroundColor(t.textFaint)
                        }
                        .shellCard(t, padding: 14)
                    }
                    .buttonStyle(.plain)
                }
                .padding(20)
            }
            .background(t.bg.ignoresSafeArea())
            .navigationTitle("More")
        }
        .fullScreenCover(isPresented: $showDev) { ContentView() }
        .sheet(isPresented: $showResearchCollection) { ResearchDataCollectionView() }
        .sheet(item: $shareTarget) { item in ActivityView(items: [item.url]) }
    }

    private func shareAllRecordings() {
        guard !zipping else { return }
        zipping = true
        Task {
            let u = await Task.detached(priority: .userInitiated) { () -> URL? in
                try? SessionStore.zip(SessionStore.root)
            }.value
            zipping = false
            if let u = u { shareTarget = ShareTarget(url: u) }
        }
    }
}

struct PrivacyView: View {
    @ObservedObject private var themeStore = ThemeStore.shared
    var body: some View {
        let t = themeStore.theme
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Your recordings stay on this phone.").font(.headline).foregroundColor(t.text)
                Text("HyperChat has no account and no server. Nothing is uploaded. Recordings are saved in this app's folder on your phone, and leave it only when you tap Share.")
                    .font(.callout).foregroundColor(t.textDim)
                Text("Reminders are local notifications. They are scheduled on this phone and do not go through any server.")
                    .font(.callout).foregroundColor(t.textDim)
                Text("This is a research prototype and not a medical device.").font(.callout).foregroundColor(t.textDim)
            }
            .padding(20)
        }
        .background(t.bg.ignoresSafeArea())
        .navigationTitle("Data & Privacy")
        .navigationBarTitleDisplayMode(.inline)
    }
}

