// ResearchDataCollection.swift — Plan 2 (SCG+PPG deep network) training-data collection feature.
//
// Lets Nana record study participants (up to the 40-60 person cohort) and tag their chest
// recordings to a participant, tracking progress toward the 3 cuff readings each participant
// needs (per the calibration research: 3 cuff points capture most of the benefit, beyond that
// diminishing returns). Reuses the EXISTING per-recording cuff fields already saved in
// meta.json (cuff_sbp/cuff_dbp, entered via the "Cuff reading (optional)" field already in
// MeasureResultView/ResultView) — no recording-side change needed, this only organizes and
// exports what's already being captured.
//
// This is additive: a new entry under More ▸ Developer, alongside the existing
// "hc_capture — test mode" row, following the same dev-tool convention. Nothing here changes
// the consumer Home/History/Insights/Reports flow.

import SwiftUI

struct ResearchParticipant: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var label: String          // e.g. "P01" — study ID, not a real name, kept separate from People.swift's Person
    var createdAt: Date = Date()
    var notes: String = ""     // optional free text (e.g. "rested", "after squats") — not required
}

/// The list of study participants, persisted locally only (no account, no server, same as the
/// rest of this project).
final class ResearchParticipantStore: ObservableObject {
    static let shared = ResearchParticipantStore()
    private let key = "hc_research_participants_v1"

    @Published var participants: [ResearchParticipant] = []

    private init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let saved = try? JSONDecoder().decode([ResearchParticipant].self, from: data) {
            participants = saved
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(participants) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    func add(label: String) {
        participants.append(ResearchParticipant(label: label))
        save()
    }

    func remove(_ p: ResearchParticipant) {
        participants.removeAll { $0.id == p.id }
        save()
        // Leave recording tags as-is; a removed participant's recordings stay tagged (historical
        // record), just no longer shown under an active participant in the picker.
    }
}

/// Folder name (chest recording) -> participant id. Separate from the consumer app's
/// RecordingOwnership (People.swift), which tags recordings to the ACTIVE app user, not a study
/// participant — a recording can in principle belong to both mappings independently.
final class ResearchRecordingTagStore {
    static let shared = ResearchRecordingTagStore()
    private let key = "hc_research_recording_tag_v1"

    private var map: [String: String] {
        get { (UserDefaults.standard.dictionary(forKey: key) as? [String: String]) ?? [:] }
        set { UserDefaults.standard.set(newValue, forKey: key) }
    }

    func tag(folder: String, participant: UUID) {
        var m = map
        m[folder] = participant.uuidString
        map = m
    }

    func untag(folder: String) {
        var m = map
        m.removeValue(forKey: folder)
        map = m
    }

    func participantID(for folder: String) -> UUID? {
        map[folder].flatMap { UUID(uuidString: $0) }
    }

    /// All folder names currently tagged to this participant.
    func folders(for participant: UUID) -> [String] {
        map.filter { $0.value == participant.uuidString }.map { $0.key }
    }
}

/// Reads cuff_sbp/cuff_dbp straight from a recording's meta.json — the same fields already
/// saved by Recorder.saveCuff(). Returns nil for either value if not entered (NSNull in the
/// saved JSON, matching the existing "optional" cuff field).
func readCuffValues(from folder: URL) -> (sbp: Double?, dbp: Double?) {
    let metaURL = folder.appendingPathComponent("meta.json")
    guard let data = try? Data(contentsOf: metaURL),
          let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
        return (nil, nil)
    }
    let sbp = obj["cuff_sbp"] as? Double
    let dbp = obj["cuff_dbp"] as? Double
    return (sbp, dbp)
}

struct ParticipantProgress {
    var recordingCount: Int
    var cuffReadingCount: Int   // recordings tagged to this participant that HAVE a cuff value saved
    var targetCuffReadings: Int = 3   // per the calibration research: 3 cuff points, diminishing returns beyond
}

func progress(for participant: ResearchParticipant) -> ParticipantProgress {
    let folders = ResearchRecordingTagStore.shared.folders(for: participant.id)
    var cuffCount = 0
    for name in folders {
        let url = SessionStore.root.appendingPathComponent(name)
        let (sbp, dbp) = readCuffValues(from: url)
        if sbp != nil && dbp != nil { cuffCount += 1 }
    }
    return ParticipantProgress(recordingCount: folders.count, cuffReadingCount: cuffCount)
}

// MARK: - UI

struct ResearchDataCollectionView: View {
    @ObservedObject private var store = ResearchParticipantStore.shared
    @State private var showAdd = false
    @State private var newLabel = ""
    @State private var exportURL: URL?
    @State private var exportError: String?
    @State private var exporting = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("Collects chest recordings (SCG + PPG, already captured the normal way) and their cuff readings, organized per study participant. Target: 3 cuff readings each. Nothing here changes how a recording is made.")
                        .font(.caption).foregroundColor(.secondary)
                }
                Section("Participants (\(store.participants.count))") {
                    if store.participants.isEmpty {
                        Text("No participants yet").foregroundColor(.secondary)
                    }
                    ForEach(store.participants) { p in
                        NavigationLink(destination: ParticipantDetailView(participant: p)) {
                            let prog = progress(for: p)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(p.label).font(.callout.weight(.semibold))
                                Text("\(prog.recordingCount) recording(s) · \(prog.cuffReadingCount)/\(prog.targetCuffReadings) cuff readings")
                                    .font(.caption).foregroundColor(prog.cuffReadingCount >= prog.targetCuffReadings ? .green : .secondary)
                            }
                        }
                    }
                    .onDelete { idx in
                        idx.forEach { store.remove(store.participants[$0]) }
                    }
                    Button("Add participant") { showAdd = true }
                }
                Section {
                    Button {
                        exportData()
                    } label: {
                        if exporting { ProgressView("Preparing…") } else { Text("Export all tagged data") }
                    }
                    .disabled(exporting || store.participants.isEmpty)
                    if let e = exportError {
                        Text(e).font(.caption).foregroundColor(.orange)
                    }
                } footer: {
                    Text("Exports a zip of every tagged recording plus a manifest.csv (participant label, recording folder, cuff SBP/DBP, timestamp) — ready to hand off for model training.")
                }
            }
            .navigationTitle("Research data collection")
            .alert("Add participant", isPresented: $showAdd) {
                TextField("Label, e.g. P01", text: $newLabel)
                Button("Add") {
                    let label = newLabel.trimmingCharacters(in: .whitespaces)
                    if !label.isEmpty { store.add(label: label) }
                    newLabel = ""
                }
                Button("Cancel", role: .cancel) { newLabel = "" }
            }
            .sheet(item: Binding(get: { exportURL.map { ShareTarget(url: $0) } }, set: { exportURL = $0?.url })) { item in
                ActivityView(items: [item.url])
            }
        }
    }

    private func exportData() {
        exporting = true
        exportError = nil
        Task {
            do {
                let url = try buildExport()
                await MainActor.run { exportURL = url; exporting = false }
            } catch {
                await MainActor.run { exportError = error.localizedDescription; exporting = false }
            }
        }
    }
}

struct ParticipantDetailView: View {
    let participant: ResearchParticipant
    @State private var recordings: [String] = []
    @State private var showPicker = false

    var body: some View {
        List {
            Section("Tagged recordings") {
                if recordings.isEmpty {
                    Text("None tagged yet").foregroundColor(.secondary)
                }
                ForEach(recordings, id: \.self) { name in
                    let url = SessionStore.root.appendingPathComponent(name)
                    let (sbp, dbp) = readCuffValues(from: url)
                    HStack {
                        Text(name).font(.caption).lineLimit(1)
                        Spacer()
                        if let s = sbp, let d = dbp {
                            Text("\(Int(s))/\(Int(d))").font(.caption.weight(.semibold)).foregroundColor(.green)
                        } else {
                            Text("no cuff reading").font(.caption2).foregroundColor(.orange)
                        }
                    }
                }
            }
            Section {
                Button("Tag a recording to this participant") { showPicker = true }
            } footer: {
                Text("Enter the cuff reading on the recording itself first (Result screen ▸ Cuff reading), then tag it here.")
            }
        }
        .navigationTitle(participant.label)
        .onAppear { reload() }
        .sheet(isPresented: $showPicker) {
            UntaggedRecordingPicker(participant: participant, onDone: { reload(); showPicker = false })
        }
    }

    private func reload() {
        recordings = ResearchRecordingTagStore.shared.folders(for: participant.id)
    }
}

/// Picks from chest recordings not yet tagged to ANY participant, to tag to this one.
struct UntaggedRecordingPicker: View {
    let participant: ResearchParticipant
    let onDone: () -> Void
    @State private var candidates: [String] = []

    var body: some View {
        NavigationStack {
            List(candidates, id: \.self) { name in
                Button(name) {
                    ResearchRecordingTagStore.shared.tag(folder: name, participant: participant.id)
                    onDone()
                }
            }
            .navigationTitle("Untagged recordings")
            .onAppear { load() }
        }
    }

    private func load() {
        let all = SessionStore.list().map { $0.lastPathComponent }.filter { $0.hasSuffix("_chest") }
        candidates = all.filter { ResearchRecordingTagStore.shared.participantID(for: $0) == nil }
    }
}

// MARK: - Export

enum ExportError: LocalizedError {
    case noTaggedRecordings
    var errorDescription: String? {
        switch self {
        case .noTaggedRecordings: return "No recordings have been tagged to any participant yet."
        }
    }
}

/// Builds a zip containing every tagged recording folder plus a manifest.csv, in the app's
/// temporary directory, ready to share via the existing ActivityView share sheet.
func buildExport() throws -> URL {
    let store = ResearchParticipantStore.shared
    var rows: [String] = ["participant_label,recording_folder,cuff_sbp,cuff_dbp,tagged_at_export"]
    var foldersToInclude: [URL] = []
    for p in store.participants {
        for name in ResearchRecordingTagStore.shared.folders(for: p.id) {
            let url = SessionStore.root.appendingPathComponent(name)
            let (sbp, dbp) = readCuffValues(from: url)
            let sbpStr = sbp.map { String($0) } ?? ""
            let dbpStr = dbp.map { String($0) } ?? ""
            rows.append("\(p.label),\(name),\(sbpStr),\(dbpStr),\(ISO8601DateFormatter().string(from: Date()))")
            foldersToInclude.append(url)
        }
    }
    guard !foldersToInclude.isEmpty else { throw ExportError.noTaggedRecordings }

    let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("hc_research_export_\(Int(Date().timeIntervalSince1970))")
    try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
    for folder in foldersToInclude {
        let dest = tmp.appendingPathComponent(folder.lastPathComponent)
        try? FileManager.default.copyItem(at: folder, to: dest)
    }
    let manifestURL = tmp.appendingPathComponent("manifest.csv")
    try rows.joined(separator: "\n").write(to: manifestURL, atomically: true, encoding: .utf8)

    return try SessionStore.zip(tmp)
}
