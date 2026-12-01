import SwiftUI

// MARK: - Real readings, read from the recordings already on the phone.
// Pulse (bpm) and pulse transit time (ms) only. No blood pressure: that needs cuff calibration, not built yet.

struct ReadingPoint: Identifiable {
    let id: URL
    let date: Date
    let hr: Double?
    let pttMs: Double?
    let good: Bool
}

/// Chest recordings that have a saved analysis, belonging to `person`, newest first. Folder names
/// are yyyyMMdd_HHmmss_mode. A recording with no owner (e.g. made via hc_capture's dev screens,
/// before this person existed) is left out -- these views are the active person's own data.
func loadReadings(limit: Int, person: UUID?) -> [ReadingPoint] {
    let f = DateFormatter()
    f.dateFormat = "yyyyMMdd_HHmmss"
    f.locale = Locale(identifier: "en_US_POSIX")
    var out: [ReadingPoint] = []
    for url in SessionStore.list() {
        if out.count >= limit { break }
        let name = url.lastPathComponent
        guard name.hasSuffix("_chest") else { continue }
        guard person == nil || RecordingOwnership.shared.personID(for: name) == person else { continue }
        guard let d = f.date(from: String(name.prefix(15))) else { continue }
        guard let r = Analyzer.loadSaved(url), let g = r.grade else { continue }
        out.append(ReadingPoint(id: url, date: d,
                                hr: r.hrPpg.isFinite ? r.hrPpg : nil,
                                pttMs: g.pttMedianMs.isFinite ? g.pttMedianMs : nil,
                                good: g.good))
    }
    return out
}

func average(_ xs: [Double]) -> Double? {
    xs.isEmpty ? nil : xs.reduce(0, +) / Double(xs.count)
}

struct DayBucket {
    let label: String
    let hr: Double?        // average pulse
    let ptt: Double?       // average PTT, good signals only
    let count: Int
}

func makeBucket(_ pts: [ReadingPoint], from: Date, to: Date, label: String) -> DayBucket {
    let inRange = pts.filter { $0.date >= from && $0.date < to }
    return DayBucket(label: label,
                     hr: average(inRange.compactMap { $0.hr }),
                     ptt: average(inRange.filter { $0.good }.compactMap { $0.pttMs }),
                     count: inRange.count)
}

/// One bucket per day, oldest first, ending today.
func dayBuckets(_ pts: [ReadingPoint], days: Int) -> [DayBucket] {
    let cal = Calendar.current
    let today = cal.startOfDay(for: Date())
    let f = DateFormatter()
    f.dateFormat = "EEE"
    var out: [DayBucket] = []
    for i in stride(from: days - 1, through: 0, by: -1) {
        guard let d0 = cal.date(byAdding: .day, value: -i, to: today),
              let d1 = cal.date(byAdding: .day, value: 1, to: d0) else { continue }
        out.append(makeBucket(pts, from: d0, to: d1, label: String(f.string(from: d0).prefix(3))))
    }
    return out
}

/// One bucket per 7 days, oldest first, ending today.
func weekBuckets(_ pts: [ReadingPoint], weeks: Int) -> [DayBucket] {
    let cal = Calendar.current
    let today = cal.startOfDay(for: Date())
    var out: [DayBucket] = []
    for w in stride(from: weeks - 1, through: 0, by: -1) {
        guard let d0 = cal.date(byAdding: .day, value: -(w * 7 + 6), to: today),
              let d1 = cal.date(byAdding: .day, value: 1 - w * 7, to: today) else { continue }
        out.append(makeBucket(pts, from: d0, to: d1, label: "Wk \(weeks - w)"))
    }
    return out
}

// MARK: - small shared pieces

struct StatusChip: View {
    let text: String
    let color: Color
    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .lineLimit(1)
            .padding(.horizontal, 9).padding(.vertical, 4)
            .foregroundColor(color)
            .background(color.opacity(0.14))
            .clipShape(Capsule())
    }
}

struct ShellCardModifier: ViewModifier {
    let t: AppTheme
    var padding: CGFloat = 16
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(t.bg2)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(t.line, lineWidth: 1))
    }
}

extension View {
    func shellCard(_ t: AppTheme, padding: CGFloat = 16) -> some View {
        modifier(ShellCardModifier(t: t, padding: padding))
    }
}

struct TrendLine: View {
    let values: [Double?]
    let color: Color
    let grid: Color

    private func pt(_ i: Int, _ v: Double, _ size: CGSize, _ lo: Double, _ span: Double) -> CGPoint {
        let n = CGFloat(max(values.count, 1))
        return CGPoint(x: size.width * (CGFloat(i) + 0.5) / n,
                       y: size.height * (1 - CGFloat((v - lo) / span)))
    }

    var body: some View {
        GeometryReader { g in
            let nums = values.compactMap { $0 }
            let lo = (nums.min() ?? 0) - 6
            let hi = (nums.max() ?? 1) + 6
            let span = max(hi - lo, 1)
            ZStack {
                ForEach(0..<4, id: \.self) { i in
                    Path { p in
                        let y = g.size.height * CGFloat(i) / 3
                        p.move(to: CGPoint(x: 0, y: y))
                        p.addLine(to: CGPoint(x: g.size.width, y: y))
                    }
                    .stroke(grid, lineWidth: 0.5)
                }
                Path { p in
                    var started = false
                    for (i, v) in values.enumerated() {
                        guard let v = v else { continue }
                        let q = pt(i, v, g.size, lo, span)
                        if started { p.addLine(to: q) } else { p.move(to: q); started = true }
                    }
                }
                .stroke(color, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                ForEach(0..<values.count, id: \.self) { i in
                    if let v = values[i] {
                        Circle().fill(color).frame(width: 8, height: 8)
                            .position(pt(i, v, g.size, lo, span))
                    }
                }
            }
        }
    }
}

struct DayLabels: View {
    let labels: [String]
    let color: Color
    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<labels.count, id: \.self) { i in
                Text(labels[i]).font(.system(size: 10)).foregroundColor(color).frame(maxWidth: .infinity)
            }
        }
    }
}

struct BarChart: View {
    let values: [Double?]
    let labels: [String]
    let color: Color
    let textColor: Color

    var body: some View {
        let maxV = max(values.compactMap { $0 }.max() ?? 1, 1)
        VStack(spacing: 6) {
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(0..<values.count, id: \.self) { i in
                    VStack(spacing: 4) {
                        if let v = values[i] {
                            Text("\(Int(v.rounded()))").font(.system(size: 9)).foregroundColor(textColor)
                        }
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(values[i] == nil ? color.opacity(0.12) : color)
                            .frame(height: values[i] == nil ? 6 : max(8, 100 * CGFloat((values[i] ?? 0) / maxV)))
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 130, alignment: .bottom)
            DayLabels(labels: labels, color: textColor)
        }
    }
}

// MARK: - 2. History

struct HistoryTabView: View {
    @ObservedObject private var themeStore = ThemeStore.shared
    @ObservedObject private var peopleStore = PeopleStore.shared
    @State private var readings: [ReadingPoint] = []
    @State private var filter = 0

    private var shown: [ReadingPoint] {
        let now = Date()
        switch filter {
        case 1: return readings.filter { $0.date > now.addingTimeInterval(-7 * 86400) }
        case 2: return readings.filter { $0.date > now.addingTimeInterval(-30 * 86400) }
        default: return readings
        }
    }

    var body: some View {
        let t = themeStore.theme
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    Picker("Range", selection: $filter) {
                        Text("All").tag(0)
                        Text("Weekly").tag(1)
                        Text("Monthly").tag(2)
                    }
                    .pickerStyle(.segmented)

                    if shown.isEmpty {
                        VStack(spacing: 8) {
                            Image(systemName: "clock").font(.system(size: 26)).foregroundColor(t.textFaint)
                            Text("No measurements here yet").font(.callout).foregroundColor(t.textDim)
                        }
                        .frame(maxWidth: .infinity).padding(.top, 50)
                    }

                    ForEach(shown) { r in
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(r.date.formatted(date: .abbreviated, time: .shortened))
                                    .font(.caption).foregroundColor(t.textFaint)
                                HStack(alignment: .firstTextBaseline, spacing: 4) {
                                    Text(r.hr == nil ? "--" : "\(Int((r.hr ?? 0).rounded()))")
                                        .font(.system(size: 22, weight: .bold, design: .rounded)).foregroundColor(t.text)
                                    Text("bpm").font(.caption).foregroundColor(t.textDim)
                                    if let p = r.pttMs {
                                        Text("· PTT \(Int(p.rounded())) ms").font(.caption).foregroundColor(t.textDim)
                                    }
                                }
                            }
                            Spacer()
                            StatusChip(text: r.good ? "Good" : "Weak", color: r.good ? t.good : t.warn)
                        }
                        .shellCard(t, padding: 14)
                    }
                }
                .padding(16)
            }
            .background(t.bg.ignoresSafeArea())
            .navigationTitle("History")
        }
        .onAppear { refresh() }
        .onChange(of: peopleStore.activeID) { _ in refresh() }
    }

    private func refresh() {
        Task {
            let person = peopleStore.activeID
            let r = await Task.detached(priority: .userInitiated) { loadReadings(limit: 120, person: person) }.value
            readings = r
        }
    }
}

// MARK: - 3. Insights

struct InsightsTabView: View {
    @ObservedObject private var themeStore = ThemeStore.shared
    @ObservedObject private var peopleStore = PeopleStore.shared
    @State private var readings: [ReadingPoint] = []
    @State private var mode = 0

    private var week: [ReadingPoint] {
        readings.filter { $0.date > Date().addingTimeInterval(-7 * 86400) }
    }

    private var facts: [String] {
        let w = week
        if w.isEmpty { return ["No measurements in the last 7 days."] }
        var out: [String] = ["\(w.count) measurement\(w.count == 1 ? "" : "s") in the last 7 days."]
        if let a = average(w.compactMap { $0.hr }) { out.append("Average pulse: \(Int(a.rounded())) bpm.") }
        let g = w.filter { $0.good }
        out.append("Good signal in \(g.count) of \(w.count).")
        let ptts = g.compactMap { $0.pttMs }
        if let a = average(ptts), let lo = ptts.min(), let hi = ptts.max() {
            out.append("Pulse transit time (good signals): average \(Int(a.rounded())) ms, range \(Int(lo.rounded()))–\(Int(hi.rounded())) ms.")
        }
        return out
    }

    var body: some View {
        let t = themeStore.theme
        let days = dayBuckets(readings, days: 7)
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    Picker("View", selection: $mode) {
                        Text("Trends").tag(0)
                        Text("Analysis").tag(1)
                    }
                    .pickerStyle(.segmented)

                    if mode == 0 {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Your pulse trend").font(.subheadline.weight(.semibold)).foregroundColor(t.text)
                            if days.contains(where: { $0.hr != nil }) {
                                TrendLine(values: days.map { $0.hr }, color: t.accent, grid: t.line).frame(height: 120)
                                DayLabels(labels: days.map { $0.label }, color: t.textFaint)
                            } else {
                                Text("Not enough data yet.").font(.caption).foregroundColor(t.textFaint)
                            }
                        }
                        .shellCard(t)

                        VStack(alignment: .leading, spacing: 10) {
                            Text("Pulse transit time (ms)").font(.subheadline.weight(.semibold)).foregroundColor(t.text)
                            if days.contains(where: { $0.ptt != nil }) {
                                TrendLine(values: days.map { $0.ptt }, color: t.accent, grid: t.line).frame(height: 120)
                                DayLabels(labels: days.map { $0.label }, color: t.textFaint)
                                Text("Good signals only.").font(.caption2).foregroundColor(t.textFaint)
                            } else {
                                Text("Not enough good signals yet.").font(.caption).foregroundColor(t.textFaint)
                            }
                        }
                        .shellCard(t)

                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("Blood pressure trend").font(.subheadline.weight(.semibold)).foregroundColor(t.text)
                                Spacer()
                                StatusChip(text: "Needs calibration", color: t.warn)
                            }
                            Text("This chart will appear after cuff calibration is added.").font(.caption).foregroundColor(t.textFaint)
                        }
                        .shellCard(t)
                    } else {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Key insights").font(.subheadline.weight(.semibold)).foregroundColor(t.text)
                            ForEach(facts, id: \.self) { f in
                                HStack(alignment: .top, spacing: 8) {
                                    Image(systemName: week.isEmpty ? "info.circle" : "checkmark.circle.fill")
                                        .foregroundColor(week.isEmpty ? t.textFaint : t.good)
                                    Text(f).font(.callout).foregroundColor(t.text)
                                }
                            }
                        }
                        .shellCard(t)
                    }
                }
                .padding(16)
            }
            .background(t.bg.ignoresSafeArea())
            .navigationTitle("Insights")
        }
        .onAppear { refresh() }
        .onChange(of: peopleStore.activeID) { _ in refresh() }
    }

    private func refresh() {
        Task {
            let person = peopleStore.activeID
            let r = await Task.detached(priority: .userInitiated) { loadReadings(limit: 120, person: person) }.value
            readings = r
        }
    }
}

// MARK: - Reports

struct ReportsView: View {
    @ObservedObject private var themeStore = ThemeStore.shared
    @ObservedObject private var peopleStore = PeopleStore.shared
    @State private var readings: [ReadingPoint] = []
    @State private var range = 0     // 0 weekly, 1 monthly (last 4 weeks)

    private var buckets: [DayBucket] {
        range == 0 ? dayBuckets(readings, days: 7) : weekBuckets(readings, weeks: 4)
    }

    private var periodReadings: [ReadingPoint] {
        let days: Double = range == 0 ? 7 : 28
        return readings.filter { $0.date > Date().addingTimeInterval(-days * 86400) }
    }

    private var periodTitle: String { range == 0 ? "Last 7 days" : "Last 4 weeks" }

    private var reportText: String {
        let p = periodReadings
        var s = "HyperChat report — \(periodTitle)\n"
        s += "Measurements: \(p.count)\n"
        if let a = average(p.compactMap { $0.hr }) { s += "Average pulse: \(Int(a.rounded())) bpm\n" }
        let g = p.filter { $0.good }
        s += "Good signal: \(g.count) of \(p.count)\n"
        if let a = average(g.compactMap { $0.pttMs }) { s += "Average pulse transit time (good signals): \(Int(a.rounded())) ms\n" }
        s += "Blood pressure: not included (needs calibration).\nResearch prototype, not a medical device."
        return s
    }

    var body: some View {
        let t = themeStore.theme
        let p = periodReadings
        let avgHr = average(p.compactMap { $0.hr })
        ScrollView {
            VStack(spacing: 14) {
                Picker("Range", selection: $range) {
                    Text("Weekly").tag(0)
                    Text("Monthly").tag(1)
                }
                .pickerStyle(.segmented)

                VStack(alignment: .leading, spacing: 14) {
                    Text(periodTitle).font(.subheadline.weight(.semibold)).foregroundColor(t.text)
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Average pulse").font(.caption).foregroundColor(t.textFaint)
                            Text(avgHr == nil ? "--" : "\(Int((avgHr ?? 0).rounded()))")
                                .font(.system(size: 30, weight: .bold, design: .rounded)).foregroundColor(t.text)
                            Text("bpm").font(.caption).foregroundColor(t.textFaint)
                        }
                        Spacer()
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Measurements").font(.caption).foregroundColor(t.textFaint)
                            Text("\(p.count)").font(.system(size: 30, weight: .bold, design: .rounded)).foregroundColor(t.text)
                        }
                        Spacer()
                    }
                    BarChart(values: buckets.map { $0.hr }, labels: buckets.map { $0.label },
                             color: t.accent, textColor: t.textFaint)
                }
                .shellCard(t)

                let good = p.filter { $0.good }.count
                HStack(spacing: 10) {
                    Image(systemName: p.isEmpty ? "info.circle" : "checkmark.circle.fill")
                        .foregroundColor(p.isEmpty ? t.textFaint : t.good)
                    Text(p.isEmpty ? "No measurements in this period." : "Good signal in \(good) of \(p.count) measurements.")
                        .font(.callout).foregroundColor(t.text)
                    Spacer()
                }
                .shellCard(t, padding: 14)

                HStack {
                    Text("Blood pressure").font(.subheadline).foregroundColor(t.text)
                    Spacer()
                    StatusChip(text: "Needs calibration", color: t.warn)
                }
                .shellCard(t, padding: 14)

                ShareLink(item: reportText) {
                    HStack(spacing: 8) {
                        Image(systemName: "square.and.arrow.up")
                        Text("Share report")
                    }
                    .font(.headline).foregroundColor(t.onAccent)
                    .frame(maxWidth: .infinity).padding(.vertical, 15)
                    .background(t.accent).clipShape(Capsule())
                }
            }
            .padding(16)
        }
        .background(t.bg.ignoresSafeArea())
        .navigationTitle("Reports")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { refresh() }
        .onChange(of: peopleStore.activeID) { _ in refresh() }
    }

    private func refresh() {
        Task {
            let person = peopleStore.activeID
            let r = await Task.detached(priority: .userInitiated) { loadReadings(limit: 200, person: person) }.value
            readings = r
        }
    }
}
