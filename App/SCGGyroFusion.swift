// SCGGyroFusion.swift — app-integration version of hc_scg_gyro_fusion_v1.py.
//
// Turns the EXISTING gyro disagreement check (which today only raises a flag) into a genuine
// second vote: fuses the accelerometer's AO pick and the gyro's gI/gJ pick into one steadier
// number via inverse-variance weighting, per RULES_scg_gyro_fusion_v1_DRAFT.md.
//
// NOT YET WIRED into the main verdict path. This file provides the fusedPick(...) function;
// integrating it into Analyzer's main PTT/verdict computation (replacing or informing the
// reported pick) is a separate step that should only happen after this is judged on NEW
// recordings, per the project's own process — this app-integration pass makes the function
// available and report-only, same caution as the multichannel PPG file.
//
// NOTE before merging: reuses the existing gyro gI/gJ extraction already in the app (per the
// v4.1 method) rather than re-deriving it — this file assumes that extraction already returns
// an array of candidate gJ times and the accelerometer path already returns AO candidate times
// with each sensor's own bootstrap SD for the recording. Where those exact function names differ
// from what's assumed here, adapt the call sites, not the fusion math itself.

import Foundation

struct FusedPickResult {
    var fusedTime: Double        // the fused AO time estimate, seconds (absolute)
    var accelTime: Double
    var gyroTime: Double
    var offsetMs: Double         // gyro minus accel, ms — same diagnostic the app already reports
    var usedWeights: (accel: Double, gyro: Double)  // inverse-variance weights actually applied
}

enum SCGGyroFusion {

    /// Inverse-variance fusion of one accelerometer pick and one gyro pick for the SAME beat.
    /// sdAccel / sdGyro are each sensor's own bootstrap SD for this recording (steadier sensor,
    /// i.e. smaller SD, gets more weight automatically). Falls back to a plain average if either
    /// SD is zero or not finite (avoids divide-by-zero without silently discarding a sensor).
    static func fuseBeat(accelTime: Double, gyroTime: Double, sdAccelMs: Double, sdGyroMs: Double) -> FusedPickResult {
        let va = sdAccelMs > 0 && sdAccelMs.isFinite ? 1.0 / (sdAccelMs * sdAccelMs) : 1.0
        let vg = sdGyroMs > 0 && sdGyroMs.isFinite ? 1.0 / (sdGyroMs * sdGyroMs) : 1.0
        let wSum = va + vg
        let fused = (accelTime * va + gyroTime * vg) / wSum
        return FusedPickResult(fusedTime: fused, accelTime: accelTime, gyroTime: gyroTime,
                               offsetMs: (gyroTime - accelTime) * 1000.0,
                               usedWeights: (accel: va / wSum, gyro: vg / wSum))
    }

    /// Whole-recording version: pairs each accelerometer pick with its nearest gyro pick (within
    /// 300 ms, matching the existing agreement-window convention), fuses each pair, and returns
    /// the fused picks plus the recording's own agreement verdict using the EXISTING v4.1 window
    /// (gJ - accel between -10 and +35 ms = "agrees").
    static func fuseRecording(accelPicks: [Double], gyroPicks: [Double],
                              sdAccelMs: Double, sdGyroMs: Double) -> (fused: [FusedPickResult], agreeCount: Int, totalCount: Int) {
        var fused: [FusedPickResult] = []
        var agree = 0
        for a in accelPicks {
            guard let j = gyroPicks.indices.min(by: { abs(gyroPicks[$0] - a) < abs(gyroPicks[$1] - a) }) else { continue }
            let g = gyroPicks[j]
            guard abs(g - a) < 0.3 else { continue }
            let r = fuseBeat(accelTime: a, gyroTime: g, sdAccelMs: sdAccelMs, sdGyroMs: sdGyroMs)
            fused.append(r)
            if r.offsetMs >= -10 && r.offsetMs <= 35 { agree += 1 }
        }
        return (fused, agree, fused.count)
    }
}
