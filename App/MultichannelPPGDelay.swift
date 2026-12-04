// MultichannelPPGDelay.swift — app-integration version of hc_multichannel_ppg_v1.py
// (confirmed via the real code, 4 Dec 2026, that ppg.csv already saves r/g/b per frame).
//
// REPORT-ONLY: computes a per-channel pulse pick and the timing delay between colour channels,
// side by side with the app's existing single-channel pick. Does NOT replace or change the
// existing PTT value anywhere. Per the approved rule (RULES_multichannel_ppg_v1_DRAFT.md):
// judge success here only on how STEADY the delay is beat-to-beat and session-to-session —
// there is no BP ground truth yet to check against.
//
// NOTE before merging: this file assumes `ppg.csv` is readable as [t: Double] with r/g/b columns
// already loaded into parallel arrays (matching Analyzer.readCSV's cols dictionary pattern seen
// in the project). It does not reuse the project's own quality-checked beat picker byte-for-byte
// (that logic lives in Analyzer.swift's channelQuality, not fully available to port here this
// session) — this is a generic bandpass+peak picker, same simplification flagged in the Python
// exploratory version. Treat results as a feasibility signal, not the final number.

import Foundation

struct ChannelDelayResult: Codable {
    var pairLabel: String   // e.g. "r-g"
    var medianMs: Double?
    var robustSdMs: Double?
    var n: Int
}

enum MultichannelPPGDelay {

    /// Pulse-foot times (seconds, absolute) for one colour channel, resampled to 240 Hz for
    /// sub-native-sample timing resolution (ppg.csv's native rate is ~120 Hz).
    static func pulseFeet(t: [Double], x: [Double], fs: Double = 240.0) -> [Double] {
        guard t.count > 50, t.count == x.count else { return [] }
        let (tg, xg) = DSP.uniform(t, x, fs: fs, t0: t.first!, t1: t.last!)
        let v = DSP.bandpass(xg, fs: fs, lo: 0.5, hi: 10.0).map { -$0 }
        let hrBand = DSP.bandpass(xg, fs: fs, lo: 0.7, hi: 3.5)
        let hr = DSP.dominantHR(hrBand, fs: fs)
        guard hr.isFinite, hr > 0 else { return [] }
        let T = 1.0 / hr
        let peaks = DSP.findPeaks(v, distance: Int(0.6 * T * fs), wl: Int(1.5 * T * fs), minRelProm: 0.0)
        var feet: [Int] = []
        for p in peaks {
            let a = max(0, p - Int(0.5 * T * fs))
            if p - a < 3 { continue }
            let f = DSP.argmin(v, a, p)
            if p - f < 2 { continue }
            feet.append(f)
        }
        return Array(Set(feet)).sorted().map { tg[$0] }
    }

    /// Delay between two already-extracted foot-time arrays: for each foot in A, pair with the
    /// nearest foot in B (within 300 ms), report median + robust SD of (A - B) in ms.
    static func pairedDelay(_ a: [Double], _ b: [Double], label: String) -> ChannelDelayResult {
        guard a.count >= 5, b.count >= 5 else {
            return ChannelDelayResult(pairLabel: label, medianMs: nil, robustSdMs: nil, n: 0)
        }
        var deltas: [Double] = []
        for ta in a {
            guard let j = b.indices.min(by: { abs(b[$0] - ta) < abs(b[$1] - ta) }) else { continue }
            if abs(b[j] - ta) < 0.3 { deltas.append((ta - b[j]) * 1000.0) }
        }
        guard deltas.count >= 5 else {
            return ChannelDelayResult(pairLabel: label, medianMs: nil, robustSdMs: nil, n: deltas.count)
        }
        return ChannelDelayResult(pairLabel: label, medianMs: DSP.median(deltas),
                                   robustSdMs: DSP.robustSD(deltas), n: deltas.count)
    }

    /// Entry point: pass the recording's loaded ppg.csv columns (t, r, g, b as parallel [Double]
    /// arrays, same shape as `SessionData.ppg` elsewhere in this project). Returns the three
    /// channel-pair delay results, report-only.
    static func analyze(t: [Double], r: [Double], g: [Double], b: [Double]) -> [ChannelDelayResult] {
        let feetR = pulseFeet(t: t, x: r)
        let feetG = pulseFeet(t: t, x: g)
        let feetB = pulseFeet(t: t, x: b)
        return [
            pairedDelay(feetR, feetG, label: "r-g"),
            pairedDelay(feetG, feetB, label: "g-b"),
            pairedDelay(feetR, feetB, label: "r-b"),
        ]
    }
}
