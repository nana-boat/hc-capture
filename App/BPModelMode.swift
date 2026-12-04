// BPModelMode.swift — Plan 1 (PPG only) vs Plan 2 (PPG + SCG) mode switch.
// Persisted preference only. Reading it has NO effect yet on BP output — neither Plan 1 nor
// Plan 2 has a real trained model yet. This is scaffolding for once they exist, so results can
// be compared head-to-head, per Nana's request (4 Dec 2026).
//
// Recording is unaffected either way: chest recordings already capture PPG + SCG + gyro every
// time regardless of this setting.

import SwiftUI

enum BPModelMode: String, CaseIterable, Identifiable {
    case ppgOnly = "ppg_only"
    case ppgPlusSCG = "ppg_plus_scg"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .ppgOnly: return "PPG only (Plan 1)"
        case .ppgPlusSCG: return "PPG + SCG (Plan 2)"
        }
    }

    var note: String {
        switch self {
        case .ppgOnly: return "Uses only the finger pulse signal."
        case .ppgPlusSCG: return "Uses the finger pulse and the chest signal together."
        }
    }
}

/// Holds the chosen BP model plan, persisted across launches. Shared app-wide, same pattern as
/// ThemeStore / RemindersStore elsewhere in this project.
final class BPModelModeStore: ObservableObject {
    static let shared = BPModelModeStore()
    private let key = "hc_bp_model_mode_v1"

    @Published var mode: BPModelMode {
        didSet { UserDefaults.standard.set(mode.rawValue, forKey: key) }
    }

    private init() {
        if let raw = UserDefaults.standard.string(forKey: key), let m = BPModelMode(rawValue: raw) {
            mode = m
        } else {
            mode = .ppgOnly
        }
    }
}

/// Row to add into MoreTabView, in the same list as the other MoreRow entries (e.g. right after
/// "Blood pressure calibration"). Opens a simple picker; no other UI change needed.
struct BPModelModeRow: View {
    @ObservedObject private var store = BPModelModeStore.shared
    @State private var showPicker = false

    var body: some View {
        Button { showPicker = true } label: {
            HStack(spacing: 12) {
                Image(systemName: "waveform.path.ecg.rectangle")
                Text("BP model")
                Spacer()
                Text(store.mode.title).font(.caption)
                Image(systemName: "chevron.right").font(.caption2)
            }
        }
        .buttonStyle(.plain)
        .confirmationDialog("BP model", isPresented: $showPicker) {
            ForEach(BPModelMode.allCases) { m in
                Button(m.title) { store.mode = m }
            }
        } message: {
            Text("Switching this has no effect yet — neither plan has a finished model. " +
                 "This is here so the two can be compared once they do.")
        }
    }
}
