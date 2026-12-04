import Foundation

// Retry trigger 2026-12-04 20:59 GMT: previous build (run 30) failed on GitHub's own macOS runner capacity, not our code -- retriggering.
// MARK: - Result types (saved as analysis/summary.json inside each recording)

struct ChannelInfo: Codable {
    var channel = ""
    var mean = 0.0
    var pulsatilityPct = 0.0
    var peakRatio = 0.0
}
