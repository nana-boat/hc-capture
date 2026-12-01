import SwiftUI

// MARK: - HyperChat shell: the consumer-facing app around HC Capture.
//
// Ink/bronze look, approved as a design concept. Everything on these screens is either a
// real number HC Capture actually measured, or an honest "not built yet" note -- there is
// no blood pressure number anywhere, because that calculation has never been built (and is
// still being researched). HC Capture itself (ContentView, in HCCaptureApp.swift) is
// UNCHANGED and only reachable from More > "hc_capture -- test mode", as the plain lab
// instrument it already is.
//
// Font note: the design concept used Fraunces/Space Grotesk (Google Fonts). Those aren't
// bundled into this app -- that needs font files added to the Xcode project, which this
// change doesn't include. System serif/monospaced (SF's "New York"/mono) stand in instead;
// close in feel, not pixel-identical to the mockup.

enum Ink {
    static let bg = Color(red: 0x0b / 255.0, green: 0x0b / 255.0, blue: 0x0c / 255.0)
    static let bg2 = Color(red: 0x15 / 255.0, green: 0x15 / 255.0, blue: 0x17 / 255.0)
    static let bg3 = Color(red: 0x1d / 255.0, green: 0x1d / 255.0, blue: 0x20 / 255.0)
    static let paper = Color(red: 0xee / 255.0, green: 0xe7 / 255.0, blue: 0xd9 / 255.0)
    static let paperDim = Color(red: 0x9a / 255.0, green: 0x94 / 255.0, blue: 0x88 / 255.0)
    static let paperFaint = Color(red: 0x5f / 255.0, green: 0x5b / 255.0, blue: 0x53 / 255.0)
    static let accent = Color(red: 0xc6 / 255.0, green: 0x96 / 255.0, blue: 0x4f / 255.0)
    static let accentDim = Color(red: 0x8a / 255.0, green: 0x6a / 255.0, blue: 0x3c / 255.0)
    static let line = Color.white.opacity(0.06)

    static func display(_ size: CGFloat, italic: Bool = false) -> Font {
        italic ? .system(size: size, design: .serif).italic() : .system(size: size, weight: .light, design: .serif)
    }
    static func mono(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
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
    init() {
        let a = UITabBarAppearance()
        a.configureWithOpaqueBackground()
        a.backgroundColor = UIColor(Ink.bg2)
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
        .tint(Ink.accent)
    }
}

// MARK: - 1. Home

struct HomeTabView: View {
    @State private var reading: LatestReading?
    @State private var showCapture = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    HStack(alignment: .lastTextBaseline, spacing: 6) {
                        Text("HyperChat").font(Ink.display(22)).foregroundColor(Ink.paper)
                        Text("3.0").font(Ink.mono(10)).foregroundColor(Ink.accent)
                            .padding(.horizontal, 7).padding(.vertical, 2)
                            .overlay(Capsule().stroke(Ink.accentDim))
                        Spacer()
                    }
                    Text(reading == nil ? "No reading yet" : "Last signal at \(reading!.whenText)")
                        .font(Ink.display(13, italic: true)).foregroundColor(Ink.paperDim)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    ZStack {
                        Circle()
                            .fill(RadialGradient(colors: [Ink.bg3, Ink.bg2, Ink.bg], center: .center, startRadius: 4, endRadius: 140))
                            .frame(width: 230, height: 230)
                        Circle().strokeBorder(Ink.line, lineWidth: 1).frame(width: 230, height: 230)
                        VStack(spacing: 4) {
                            if let r = reading, let hr = r.hr {
                                Text("LATEST PULSE").font(Ink.mono(9)).foregroundColor(Ink.paperFaint).tracking(2)
                                Text("\(Int(hr.rounded()))").font(Ink.mono(44, weight: .bold)).foregroundColor(Ink.paper)
                                Text("BPM · \(r.good ? "GOOD SIGNAL" : "WEAK SIGNAL")")
                                    .font(Ink.mono(10)).foregroundColor(Ink.accent).tracking(1)
                            } else {
                                Text("NO READING YET").font(Ink.mono(9)).foregroundColor(Ink.paperFaint).tracking(2)
                                Text("--").font(Ink.mono(44, weight: .bold)).foregroundColor(Ink.paperDim)
                                Text("TAP MEASURE TO START").font(Ink.mono(10)).foregroundColor(Ink.paperFaint).tracking(1)
                            }
                        }
                    }

                    Text("HyperChat measures your pulse signal for research. It does not show blood pressure.")
                        .font(.caption).foregroundColor(Ink.paperFaint).multilineTextAlignment(.center)
                        .padding(.horizontal, 10)

                    Button { showCapture = true } label: {
                        Text("MEASURE").font(Ink.mono(13, weight: .semibold)).tracking(2)
                            .foregroundColor(Ink.paper)
                            .frame(maxWidth: 220).padding(.vertical, 14)
                            .background(Ink.bg2).overlay(Capsule().stroke(Ink.accentDim))
                            .clipShape(Capsule())
                    }
                    Text("Opens the same real capture screen as More ▸ hc_capture — a streamlined one-tap flow hasn't been built yet.")
                        .font(.caption2).foregroundColor(Ink.paperFaint).multilineTextAlignment(.center)
                        .padding(.horizontal, 20)
                }
                .padding(20)
            }
            .background(Ink.bg.ignoresSafeArea())
            .navigationBarHidden(true)
        }
        .onAppear { reading = loadLatestChestReading() }
        .fullScreenCover(isPresented: $showCapture) { ContentView() }
    }
}

// MARK: - 2. History

struct HistoryTabView: View {
    @State private var items: [RecordingItem] = []

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if items.isEmpty {
                        Text("No recordings yet")
                            .font(Ink.display(14, italic: true)).foregroundColor(Ink.paperDim)
                            .frame(maxWidth: .infinity, alignment: .center).padding(.top, 60)
                    }
                    ForEach(items) { it in
                        HStack {
                            Text(it.title).font(Ink.mono(13)).foregroundColor(Ink.paper).lineLimit(1)
                            Spacer()
                            Text(it.chip.0).font(Ink.mono(10))
                                .foregroundColor(it.chip.1 == .good ? Ink.accent : Ink.paperDim)
                        }
                        .padding(.vertical, 12)
                        Divider().background(Ink.line)
                    }
                }
                .padding(20)
            }
            .background(Ink.bg.ignoresSafeArea())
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
    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                Image(systemName: "chart.xyaxis.line").font(.system(size: 30)).foregroundColor(Ink.paperFaint)
                Text("Insights aren't built yet").font(Ink.display(15, italic: true)).foregroundColor(Ink.paperDim)
                Text("This will show trends across your recordings once that feature exists.")
                    .font(.caption).foregroundColor(Ink.paperFaint).multilineTextAlignment(.center)
                    .padding(.horizontal, 40)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Ink.bg.ignoresSafeArea())
            .navigationTitle("Insights")
        }
    }
}

// MARK: - 4. Reminders (honest: not built)

struct RemindersTabView: View {
    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                Image(systemName: "bell").font(.system(size: 30)).foregroundColor(Ink.paperFaint)
                Text("Reminders aren't built yet").font(Ink.display(15, italic: true)).foregroundColor(Ink.paperDim)
                Text("This will let you schedule regular measurements once that feature exists.")
                    .font(.caption).foregroundColor(Ink.paperFaint).multilineTextAlignment(.center)
                    .padding(.horizontal, 40)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Ink.bg.ignoresSafeArea())
            .navigationTitle("Reminders")
        }
    }
}

// MARK: - 5. More (HC Capture lives here, as the dev/test tool it is)

struct MoreRow: View {
    let icon: String
    let title: String
    let note: String
    var body: some View {
        HStack {
            Image(systemName: icon).foregroundColor(Ink.paperDim).frame(width: 20)
            Text(title).font(Ink.mono(13)).foregroundColor(Ink.paper)
            Spacer()
            Text(note).font(.caption2).foregroundColor(Ink.paperFaint)
        }
        .padding(.vertical, 13)
    }
}

struct MoreTabView: View {
    @State private var showDev = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    MoreRow(icon: "person", title: "Profile", note: "Not built yet")
                    Divider().background(Ink.line)
                    MoreRow(icon: "bell", title: "Notifications", note: "Not built yet")
                    Divider().background(Ink.line)
                    MoreRow(icon: "shield", title: "Data & Privacy", note: "Not built yet")
                    Divider().background(Ink.line)
                    MoreRow(icon: "doc.text", title: "Export Reports", note: "Use test mode for now")
                    Divider().background(Ink.line)
                    MoreRow(icon: "info.circle", title: "About", note: "v\(AppInfo.version)")

                    Text("DEVELOPER").font(Ink.mono(9)).foregroundColor(Ink.paperFaint).tracking(2)
                        .padding(.top, 22).padding(.bottom, 6)

                    Button { showDev = true } label: {
                        HStack {
                            Image(systemName: "waveform.path.ecg").foregroundColor(Ink.paperDim)
                            Text("hc_capture — test mode").font(Ink.mono(12)).foregroundColor(Ink.paper)
                            Spacer()
                            Text("DEV").font(Ink.mono(8)).foregroundColor(Ink.accent)
                                .padding(.horizontal, 5).padding(.vertical, 1)
                                .overlay(Capsule().stroke(Ink.accentDim))
                            Image(systemName: "chevron.right").font(.caption2).foregroundColor(Ink.paperFaint)
                        }
                        .padding(.vertical, 13).padding(.horizontal, 14)
                        .background(Ink.bg2)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                }
                .padding(.horizontal, 20).padding(.top, 10)
            }
            .background(Ink.bg.ignoresSafeArea())
            .navigationTitle("More")
        }
        .fullScreenCover(isPresented: $showDev) { ContentView() }
    }
}
