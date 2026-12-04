import Foundation

/// Gyro-based valve-opening cross-check (port of hc_pick_checks_v4_1.py / RULES_pick_checks_v4_1.md),
/// extended with the two "which peaks mean what" cases Boat identified so the checks interpret a
/// candidate's distance from P the way the physiology actually works, not by an arbitrary ms window:
///
///  - VERY CLOSE (roughly <20 ms): the ultrasound fiducial-point study (Sorensen et al. 2018) found
///    two peaks under ~15 ms apart are both part of ONE valve-opening event, not two different events.
///    A candidate this close to P is merged into P — it must never be treated as a competing bump, must
///    never trip the order flag, and must never be offered to the gyro as a different answer than P.
///  - TEXTBOOK-RANGE APART: a real second event (the mitral valve closing, before the aortic valve
///    opens) sits at the isovolumic contraction time, reported around 40-76 ms in healthy adults
///    (several echo studies). The original order-check window (30-65 ms) was pig-only and narrower than
///    that; it is widened here to the human evidence with a margin on both sides, so a slightly longer
///    or shorter gap than the pig data isn't silently missed.
///  - FARTHER THAN THAT: not a case either piece of evidence covers. Left exactly as before — no
///    guess, "couldn't confirm".
///
/// The phone already records the gyroscope (MotionSCG.swift, gyro.csv) but nothing on the phone used it
/// until now — the check lived only in the laptop script. This resolves which SCG candidate bump is the
/// true valve opening, so an ambiguous "two similar bumps" case can be confirmed instead of only flagged.
///
/// All times are milliseconds relative to the finger-pulse foot (negative = before the foot), the same
/// convention the rest of Analyzer.swift and the laptop script use for "P" and the candidate list.
enum PickChecks {
    /// Below this, two peaks are one event (Sorensen et al.: pairs under ~15 ms apart). 20 ms keeps a
    /// small margin above that boundary rather than cutting exactly on it.
    static let sameEventMs = 20.0
    /// The human isovolumic-contraction-time window a real second event (mitral close -> aortic open)
    /// should fall in, widened from the original pig-only 30-65 ms band with margin on both sides.
    static let orderLoMs = sameEventMs, orderHiMs = 90.0
    static let gjTolMs = 5.0                            // a candidate up to 5 ms after gJ still counts as "at gJ"
    static let gapLoMs = 15.0, gapHiMs = 60.0           // gI to gJ (the gyro's own valve-opening wave shape — unrelated to the SCG bump spacing above, left as published)
    static let pairRel = 0.30                            // fraction of the window's largest |value|
    static let clearMs = 10.0                            // odd/even gJ agreement
    static let notPMs = 10.0                             // a candidate within 10 ms of P counts as P itself
    static let candRel = 0.40                            // candidate prominence, fraction of window range

    struct Candidate { var ms: Double; var v: Double }

    /// All upward peaks in `seg` with a negative peak within 60 ms before them and prominence at least
    /// `rel` of the window's range — every qualifying candidate, not just the most prominent one.
    /// `windowStartMs` is the time (ms, negative, relative to the foot) of seg's first sample.
    static func allCandidates(_ seg: [Double], windowStartMs: Double, fs: Double, rel: Double = candRel) -> [Candidate] {
        guard seg.count >= 10, let mx = seg.max(), let mn = seg.min() else { return [] }
        let rng = mx - mn
        guard rng > 0 else { return [] }
        let pos = DSP.localMax(seg)
        let neg = DSP.localMax(seg.map { -$0 })
        let nw = Int(0.06 * fs)
        var out: [Candidate] = []
        for i in pos {
            let p = DSP.prominence(seg, i, seg.count)
            if p >= rel * rng && neg.contains(where: { $0 < i && $0 >= i - nw }) {
                out.append(Candidate(ms: windowStartMs + 1000 * Double(i) / fs, v: seg[i]))
            }
        }
        return out.sorted { $0.ms < $1.ms }
    }

    /// Drops any candidate within `sameEventMs` of P (same valve-opening event, not a competing bump —
    /// see the Sorensen finding above) before the order/gyro checks ever see it. Call this once on the
    /// raw candidate list before using it for anything that decides between P and another bump.
    static func mergeSameEvent(_ candidates: [Candidate], pMs: Double) -> [Candidate] {
        candidates.filter { abs($0.ms - pMs) > sameEventMs }
    }

    /// Is there a real second-event candidate (textbook isovolumic-contraction range) after P? If so,
    /// P may be the earlier of a close pair — in the pig reference data (the only ground-truth check we
    /// have for which one is right), that was always the wrong choice. Candidates within `sameEventMs`
    /// of P must already be removed by `mergeSameEvent` before calling this, or a same-event ripple could
    /// be mistaken for a second valve event.
    static func orderFlag(_ candidates: [Candidate], pMs: Double) -> Bool {
        candidates.contains { orderLoMs <= ($0.ms - pMs) && ($0.ms - pMs) <= orderHiMs }
    }

    /// Head-to-foot axis and its sign, from the accelerometer's gravity mean at rest (RULES step 1).
    /// CoreMotion reads about -1 g on an axis pointing up, so that axis points to the head if its mean is negative.
    static func headFootAxis(_ grav: [Double]) -> (axis: Int, sign: Double) {
        let ax = abs(grav[0]) > abs(grav[1]) ? 0 : 1
        return (ax, grav[ax] < 0 ? -1.0 : 1.0)
    }

    /// gI = trough, gJ = the highest peak 15-60 ms after it, both at least 30% of the window's largest
    /// |value|. Several qualifying pairs: keep the one with the largest peak-to-trough size.
    /// Returns (gJ, gI) in ms relative to the foot, or nil if no pair qualifies.
    static func gyroPair(_ seg: [Double], windowStartMs: Double, fs: Double) -> (gJ: Double, gI: Double)? {
        guard let mx = seg.map({ abs($0) }).max(), mx.isFinite, mx > 0 else { return nil }
        let pos = DSP.localMax(seg), neg = DSP.localMax(seg.map { -$0 })
        let gapLo = Int(gapLoMs / 1000 * fs), gapHi = Int(gapHiMs / 1000 * fs)
        var bestJ = -1, bestI = -1
        var bestScore = -Double.infinity
        for j in pos where seg[j] >= pairRel * mx {
            let tr = neg.filter { j - $0 >= gapLo && j - $0 <= gapHi && seg[$0] <= -pairRel * mx }
            guard let i = tr.min(by: { seg[$0] < seg[$1] }) else { continue }
            let score = seg[j] - seg[i]
            if score > bestScore { bestScore = score; bestJ = j; bestI = i }
        }
        guard bestJ >= 0 else { return nil }
        return (windowStartMs + 1000 * Double(bestJ) / fs, windowStartMs + 1000 * Double(bestI) / fs)
    }

    /// Outcome of the cross-check for one recording.
    struct Result {
        var sameEvent = false        // the "second bump" was within sameEventMs of P — not a real pair at all
        var clear = false
        var gJms: Double?
        var gIms: Double?
        var gyroSdMs: Double?         // half the odd/even gJ disagreement -- a rough per-recording steadiness
                                       // proxy for the gyro pick, used to weight SCG+gyro fusion (4 Dec 2026)
        var gyroAOms: Double?        // latest candidate at or before gJ + 5 ms
        var gyroFlag = false         // clear AND the gyro's AO is more than 10 ms from P
        var orderFlagged = false
        var resolvedMs: Double?      // what to actually use as AO, if the checks let us correct P
        var note: String?            // non-blocking explanation for the Result screen / logs
    }

    /// Runs the order check and, if the gyro gives a clear reading, the gyro check, then decides whether
    /// the original pick P should be trusted, corrected, or left as an unresolved "couldn't confirm".
    ///
    /// `rawCandidates` is the full, unfiltered candidate list (from `allCandidates`) — this function does
    /// the same-event merge itself, so callers should NOT pre-filter it.
    ///
    /// `gyroRows` are the SAME per-beat windows as the SCG ensemble template (same beat centres, same
    /// pre/post span) built from the gyro signal instead of the accelerometer. `winA..<winB` slices each
    /// row down to the pttLo..pttHi window, and `windowStartMs` is that slice's own ms offset (negative,
    /// relative to the foot) — the same frame `rawCandidates` and `pMs` are already expressed in.
    static func evaluate(gyroRows: [[Double]], winA: Int, winB: Int, fs: Double, windowStartMs: Double,
                         rawCandidates: [Candidate], pMs: Double) -> Result {
        var r = Result()
        let candidates = mergeSameEvent(rawCandidates, pMs: pMs)
        // True only when the single nearest other peak is a same-event ripple, not a real second bump.
        r.sameEvent = rawCandidates.contains { abs($0.ms - pMs) <= sameEventMs } && candidates.isEmpty
        guard gyroRows.count >= 6, winB > winA else { return r }
        func windowed(_ rows: [[Double]]) -> [[Double]] {
            rows.compactMap { row -> [Double]? in
                guard winB <= row.count else { return nil }
                return Array(row[winA..<winB])
            }
        }
        let full = windowed(gyroRows)
        guard full.count >= 6 else { return r }
        let tmplFull = DSP.columnMedian(full)
        guard let fullPair = gyroPair(tmplFull, windowStartMs: windowStartMs, fs: fs) else { return r }
        var odd: [[Double]] = [], even: [[Double]] = []
        for (i, row) in full.enumerated() { if i % 2 == 0 { even.append(row) } else { odd.append(row) } }
        let oddPair = odd.count >= 3 ? gyroPair(DSP.columnMedian(odd), windowStartMs: windowStartMs, fs: fs) : nil
        let evenPair = even.count >= 3 ? gyroPair(DSP.columnMedian(even), windowStartMs: windowStartMs, fs: fs) : nil
        let clear = oddPair != nil && evenPair != nil
            && abs(oddPair!.gJ - fullPair.gJ) <= clearMs && abs(evenPair!.gJ - fullPair.gJ) <= clearMs
        r.clear = clear
        r.gJms = fullPair.gJ
        r.gIms = fullPair.gI
        if let op = oddPair, let ep = evenPair {
            r.gyroSdMs = abs(op.gJ - ep.gJ) / 2.0
        }
        r.orderFlagged = orderFlag(candidates, pMs: pMs)
        if r.sameEvent {
            r.note = "the two bumps are under 20 ms apart — one valve-opening event, not an ambiguity; kept the original pick"
            r.resolvedMs = pMs
            return r
        }
        guard clear else {
            r.note = "two similar bumps — gyro check inconclusive, kept the original pick"
            return r
        }
        let upto = (candidates.map { $0.ms } + [pMs]).filter { $0 <= fullPair.gJ + gjTolMs }
        r.gyroAOms = upto.max()
        guard let ao = r.gyroAOms else { return r }
        r.gyroFlag = abs(ao - pMs) > notPMs
        if !r.gyroFlag {
            r.note = "two similar bumps — gyro confirms the original pick"
            r.resolvedMs = pMs
        } else if r.orderFlagged {
            r.note = String(format: "two similar bumps — gyro and order both point to %.0f ms instead of the original %.0f ms; corrected", ao, pMs)
            r.resolvedMs = ao
        } else {
            r.note = "two similar bumps — gyro disagrees with the original pick but the order check does not; kept the original pick"
        }
        return r
    }
}
