import SwiftUI

// MARK: - Measure flow (consumer look around the real recorder)
//
// Same Recorder, same positioning screen (GetReadyView), same saving and analysis as HC Capture.
// Only the intro, the "measuring" screen and the result screen are restyled.
// No blood pressure is shown: the BP row says "Needs calibration".

struct MeasureFlowView: View {
    @StateObject private var rec = Recorder()
    @ObservedObject private var themeStore = ThemeStore.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let t = themeStore.theme
        NavigationStack {
            Group {
                switch rec.phase {
                case .idle: MeasureIntroView(rec: rec, onClose: { dismiss() })
                case .preparing: GetReadyView(rec: rec)
                case .recording, .saving: MeasuringView(rec: rec)
                case .done: MeasureResultView(rec: rec, onDone: { rec.newRecording(); dismiss() })
                }
            }
        }
        .tint(t.accent)
        .preferredColorScheme(t.isDark ? .dark : .light)
        .sheet(item: $rec.shareItem) { item in ActivityView(items: [item.url]) }
    }
}

struct MeasureIntroView: View {
    @ObservedObject var rec: Recorder
    @ObservedObject private var themeStore = ThemeStore.shared
    let onClose: () -> Void

    private let tips: [(String, String)] = [
        ("person.fill", "Sit back and rest for a few minutes."),
        ("hand.point.up.left", "Cover the camera and the flash with your fingertip."),
        ("iphone", "Put the phone on your chest, screen against your skin."),
        ("wind", "Stay still, breathe normally, and do not talk.")
    ]

    var body: some View {
        let t = themeStore.theme
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Ready to measure?").font(t.heading(28)).foregroundColor(t.text)
                Text("A measurement takes about a minute.").font(.subheadline).foregroundColor(t.textDim)

                VStack(alignment: .leading, spacing: 14) {
                    ForEach(0..<tips.count, id: \.self) { i in
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: tips[i].0).foregroundColor(t.accent).frame(width: 24)
                            Text(tips[i].1).font(.callout).foregroundColor(t.text)
                            Spacer(minLength: 0)
                        }
                    }
                }
                .shellCard(t)

                HStack {
                    Text("Spot").font(.callout).foregroundColor(t.textDim)
                    Spacer()
                    Text(rec.placement.title).font(.callout.weight(.semibold)).foregroundColor(t.text)
                }
                .shellCard(t, padding: 14)

                if let e = rec.errorMessage {
                    Text(e).font(.callout).foregroundColor(t.warn)
                }

                Button {
                    Task { await rec.start() }
                } label: {
                    Text("Start").font(.headline).foregroundColor(t.onAccent)
                        .frame(maxWidth: .infinity).padding(.vertical, 16)
                        .background(t.accent).clipShape(Capsule())
                }

                Text("The phone will guide you into place, then start by itself.")
                    .font(.caption).foregroundColor(t.textFaint)
            }
            .padding(20)
        }
        .background(t.bg.ignoresSafeArea())
        .navigationTitle("Measure")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) { Button("Close") { onClose() } }
        }
        .onAppear { rec.mode = .chest }
    }
}

struct StepRow: View {
    let t: AppTheme
    let text: String
    let state: Int     // 0 waiting, 1 working, 2 done, 3 later

    var body: some View {
        HStack(spacing: 10) {
            Group {
                if state == 2 {
                    Image(systemName: "checkmark.circle.fill").foregroundColor(t.good)
                } else if state == 1 {
                    Image(systemName: "circle.dotted").foregroundColor(t.accent)
                } else {
                    Image(systemName: "circle").foregroundColor(t.textFaint)
                }
            }
            .frame(width: 22)
            Text(text).font(.callout).foregroundColor(state == 3 ? t.textFaint : t.text)
            Spacer()
            if state == 3 { Text("Later").font(.caption).foregroundColor(t.textFaint) }
        }
    }
}

struct MeasuringView: View {
    @ObservedObject var rec: Recorder
    @ObservedObject private var themeStore = ThemeStore.shared

    private var progress: Double {
        rec.targetS > 0 ? min(1, Double(rec.elapsedS) / Double(rec.targetS)) : 0
    }
    private var secondsLeft: Int { max(0, rec.targetS - rec.elapsedS) }

    var body: some View {
        let t = themeStore.theme
        let fingerOK = Double(rec.live.r) > 60
        let heartOK = rec.live.beat.lock.isFinite && rec.live.beat.lock > 6
        ScrollView {
            VStack(spacing: 18) {
                if rec.phase == .saving {
                    ProgressView("Saving…").padding(.top, 60)
                } else {
                    Text("Please stay still…").font(t.heading(26)).foregroundColor(t.text).padding(.top, 8)
                    Text("Keep your finger on the camera and breathe normally.")
                        .font(.subheadline).foregroundColor(t.textDim).multilineTextAlignment(.center)

                    ZStack {
                        Circle().stroke(t.accent.opacity(0.15), lineWidth: 12)
                        Circle().trim(from: 0, to: CGFloat(progress))
                            .stroke(t.accent, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                        VStack(spacing: 4) {
                            Image(systemName: "heart.fill").font(.system(size: 26)).foregroundColor(t.accent)
                            Text("\(secondsLeft)s").font(.system(size: 40, weight: .bold, design: .rounded)).foregroundColor(t.text)
                        }
                    }
                    .frame(width: 190, height: 190)
                    .padding(.vertical, 6)

                    VStack(alignment: .leading, spacing: 12) {
                        StepRow(t: t, text: "Collecting finger pulse", state: fingerOK ? 2 : 1)
                        StepRow(t: t, text: "Finding the chest heartbeat", state: heartOK ? 2 : 1)
                        StepRow(t: t, text: "Measuring pulse transit time", state: progress >= 1 ? 2 : 1)
                        StepRow(t: t, text: "Estimating blood pressure", state: 3)
                    }
                    .shellCard(t)

                    HeartbeatLine(rec: rec)

                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "lightbulb").foregroundColor(t.accent)
                        Text("Tip: avoid moving your hand or talking during the measurement.")
                            .font(.caption).foregroundColor(t.textDim)
                        Spacer(minLength: 0)
                    }
                    .padding(14).frame(maxWidth: .infinity, alignment: .leading)
                    .background(t.soft).clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                    HoldButton(title: "Hold to stop", color: t.warn) { _ in rec.stopEarly() }
                    Text("The button needs a 1.5 second hold.").font(.caption2).foregroundColor(t.textFaint)
                }
            }
            .padding(20)
        }
        .background(t.bg.ignoresSafeArea())
        .navigationBarBackButtonHidden(true)
        .navigationBarHidden(true)
        .persistentSystemOverlays(.hidden)
        .defersSystemGestures(on: .all)
    }
}

struct MeasureResultView: View {
    @ObservedObject var rec: Recorder
    @ObservedObject private var themeStore = ThemeStore.shared
    @ObservedObject private var peopleStore = PeopleStore.shared
    let onDone: () -> Void
    @State private var showCuff = false

    private func row(_ t: AppTheme, _ label: String, _ value: String, chip: Bool = false) -> some View {
        HStack {
            Text(label).font(.callout).foregroundColor(t.textDim)
            Spacer()
            if chip { StatusChip(text: value, color: t.warn) }
            else { Text(value).font(.callout.weight(.semibold)).foregroundColor(t.text) }
        }
        .padding(.vertical, 6)
    }

    var body: some View {
        let t = themeStore.theme
        ScrollView {
            VStack(spacing: 16) {
                if rec.analyzing {
                    ProgressView("Analysing…").padding(.top, 60)
                } else if let e = rec.analysisError {
                    Text(e).font(.callout).foregroundColor(t.warn).shellCard(t)
                } else if let a = rec.analysis, let g = a.grade {
                    Image(systemName: g.good ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .font(.system(size: 64)).foregroundColor(g.good ? t.good : t.warn).padding(.top, 10)
                    Text(g.good ? "Measurement complete" : "The signal was weak")
                        .font(t.heading(26)).foregroundColor(t.text)

                    VStack(spacing: 0) {
                        row(t, "Pulse rate", "\(fmt(a.hrPpg, "%.0f")) bpm")
                        Divider().background(t.line)
                        row(t, "Pulse transit time", "\(fmt(g.pttMedianMs, "%.0f")) ms")
                        Divider().background(t.line)
                        row(t, "Measured at", rec.lastTime.isEmpty ? "now" : rec.lastTime)
                        Divider().background(t.line)
                        row(t, "Blood pressure", "Needs calibration", chip: true)
                    }
                    .shellCard(t, padding: 14)

                    if !g.reasons.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(g.reasons, id: \.self) { Text("• " + $0) }
                        }
                        .font(.caption).foregroundColor(t.warn).shellCard(t, padding: 14)
                    }
                    if a.isFlagged {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(a.flags ?? [], id: \.self) { Text("• " + $0) }
                        }
                        .font(.caption).foregroundColor(t.warn).shellCard(t, padding: 14)
                    }
                } else {
                    Text("No result.").font(.callout).foregroundColor(t.textDim).padding(.top, 60)
                }

                if let e = rec.errorMessage {
                    Text(e).font(.callout).foregroundColor(t.warn)
                }

                // Cuff reading: kept, because it is the data later calibration needs.
                VStack(alignment: .leading, spacing: 8) {
                    Button { showCuff.toggle() } label: {
                        HStack {
                            Text("Cuff reading (optional)").foregroundColor(t.text)
                            Spacer()
                            Text(showCuff ? "Close" : "Add").foregroundColor(t.accent)
                        }
                        .font(.callout)
                    }
                    if showCuff {
                        TextField("Systolic (mmHg)", text: $rec.cuffSBP).keyboardType(.numberPad).textFieldStyle(.roundedBorder)
                        TextField("Diastolic (mmHg)", text: $rec.cuffDBP).keyboardType(.numberPad).textFieldStyle(.roundedBorder)
                        TextField("Notes (posture, activity)", text: $rec.notes).textFieldStyle(.roundedBorder)
                        Button("Save to this recording") { rec.saveCuff() }.font(.callout.weight(.semibold))
                        if !rec.savedNote.isEmpty {
                            Text(rec.savedNote).font(.caption).foregroundColor(t.textFaint)
                        }
                    }
                }
                .shellCard(t)

                if let a = rec.analysis {
                    NavigationLink(destination: AnalysisDetailView(r: a)) {
                        Text("View details").font(.headline).foregroundColor(t.accent)
                            .frame(maxWidth: .infinity).padding(.vertical, 15)
                            .overlay(Capsule().stroke(t.accent, lineWidth: 1.5))
                    }
                }
                if let f = rec.currentFolder {
                    Button { rec.share(f) } label: {
                        Text("Share recording").font(.callout).foregroundColor(t.accent)
                    }
                }
                Button(action: onDone) {
                    Text("Done").font(.headline).foregroundColor(t.onAccent)
                        .frame(maxWidth: .infinity).padding(.vertical, 16)
                        .background(t.accent).clipShape(Capsule())
                }
            }
            .padding(20)
        }
        .background(t.bg.ignoresSafeArea())
        .onAppear {
            // Tag this recording as the active person's own, so History/Insights/Reports show it to them.
            if let folder = rec.currentFolder, let person = peopleStore.activeID {
                RecordingOwnership.shared.assign(folder: folder.lastPathComponent, person: person)
            }
        }
        .navigationTitle("Result")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
    }
}
