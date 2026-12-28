import BonkCore
import Foundation

enum JellyfishChecks {
    static func run() throws {
        try schedule()
        try alwaysJellyfish()
        try surprisesOnScreen()
        try blooms()
        try ownLight()
        print("Jellyfish checks passed: first surprise 25-40 s in, then every 45-80 s with no repeats and all five in each round, a jellyfish on every display at every moment and two or more 90% of the time, each surprise crosses a display, a finished agent blooms a jellyfish that grows and rises away, no surprises with motion reduced, no more than about a quarter of the jellyfish make their own light, flashing one at a time with 6 s or more of dark water between flashes and a flash at least every 20 s on average, each reaching full strength and dimmed behind the clock, every flash lights the water in its colour and its neighbours catch it")
    }

    private static let arrangements: [[CGRect]] = [
        [CGRect(x: 0, y: 0, width: 1_512, height: 982)],
        WhaleChecks.userFrames,
        [CGRect(x: 0, y: 0, width: 1_440, height: 900), CGRect(x: -560, y: 900, width: 2_560, height: 1_440)],
        [CGRect(x: 0, y: 0, width: 1_920, height: 1_080), CGRect(x: 1_920, y: 0, width: 1_920, height: 1_080),
         CGRect(x: -1_920, y: 0, width: 1_920, height: 1_080)]
    ]

    private static func schedule() throws {
        for frames in arrangements {
            for seed in UInt64(1)...20 {
                let sea = JellySea(frames: frames, seed: seed)
                let events = sea.events
                try require(JellySea.firstSurprise.contains(events[0].start), "The first surprise must come 25-40 s into a session")
                try require(sea.event(at: events[0].start - 0.1) == nil, "Nothing plays before the first surprise")
                try require(JellySea(frames: frames, seed: seed).events == events, "The same session must get the same surprises")
                for i in 0..<100 {
                    let (a, b) = (events[i], events[i + 1])
                    try require(JellySea.gap.contains(b.start - a.start), "Surprises must come 45-80 s apart")
                    try require(a.end < b.start, "Surprises must not overlap")
                    try require(a.kind != b.kind, "The same surprise must not play twice in a row")
                    try require(sea.event(at: a.start + 1) == a, "The surprise must be found while it plays")
                    try require(sea.event(at: a.end + 0.1) == nil, "Nothing plays between surprises")
                }
                for round in 0..<20 {
                    let kinds = Set(events[(round * 5)..<(round * 5 + 5)].map(\.kind))
                    try require(kinds.count == JellySea.Surprise.allCases.count, "Every round of five must play each surprise once")
                }
            }
        }
    }

    private static func alwaysJellyfish() throws {
        for frames in arrangements {
            for seed in UInt64(1)...6 {
                let sea = JellySea(frames: frames, seed: seed)
                var crowded = Array(repeating: 0, count: frames.count)
                for step in 0..<1_200 {
                    let scene = sea.scene(at: Double(step) / 2, surprises: false)
                    for (i, frame) in frames.enumerated() {
                        let shown = scene.jellies.filter { frame.contains($0.center) }.count
                        try require(shown >= 1, "Every display must always show a jellyfish (none on \(frame) at \(Double(step) / 2) s)")
                        if shown >= 2 { crowded[i] += 1 }
                    }
                }
                try require(crowded.allSatisfy { $0 >= 1_080 }, "Every display must show two or more jellyfish 90% of the time (\(crowded) of 1200)")
                let still = sea.scene(at: sea.events[0].start + 1, surprises: false)
                try require(still.event == nil && still.whale == nil && still.giant == nil && still.fish.isEmpty && still.babies.isEmpty,
                            "With motion reduced there are no surprises")
            }
        }
    }

    private static func surprisesOnScreen() throws {
        for frames in arrangements {
            for seed in UInt64(1)...10 {
                let sea = JellySea(frames: frames, seed: seed)
                for event in sea.events.prefix(15) {
                    let duration = event.end - event.start
                    let times = stride(from: event.start, to: event.end, by: duration / 40).map { $0 }
                    let onScreen = times.contains { t in
                        let scene = sea.scene(at: t)
                        switch event.kind {
                        case .whale:
                            guard let pose = scene.whale else { return false }
                            return frames.contains { $0.contains(CGPoint(x: pose.x, y: pose.y)) }
                        case .giant:
                            guard let giant = scene.giant else { return false }
                            return frames.contains { $0.contains(giant.center) }
                        case .school:
                            return scene.fish.filter { fish in frames.contains { $0.contains(fish.center) } }.count >= 14
                        case .brood:
                            return scene.babies.filter { baby in frames.contains { $0.contains(baby.center) } }.count >= 8
                        case .glowWave:
                            return scene.jellies.contains { jelly in jelly.brightness > 1.2 && frames.contains { $0.contains(jelly.center) } }
                        }
                    }
                    try require(onScreen, "The \(event.kind) surprise must cross a display (seed \(seed))")
                }
            }
        }
    }

    private static func blooms() throws {
        for frames in arrangements {
            let sea = JellySea(frames: frames, seed: 7)
            try require(sea.scene(at: 99, finishes: [100]).blooms.isEmpty, "No jellyfish before the agent finishes")
            let early = sea.scene(at: 100.5, finishes: [100]).blooms, grown = sea.scene(at: 104, finishes: [100]).blooms
            try require(early.count == 1 && grown.count == 1, "A finished agent must bloom one jellyfish")
            try require(sea.main.contains(early[0].jelly.center), "It must bloom on the main display")
            try require(early[0].flash > 0.5 && grown[0].flash == 0, "A ring of light marks the bloom, then fades")
            try require(early[0].jelly.radius < grown[0].jelly.radius, "The new jellyfish must grow as it appears")
            try require(grown[0].jelly.center.y > early[0].jelly.center.y, "The new jellyfish must rise")
            try require(sea.scene(at: 400, finishes: [100]).blooms.isEmpty, "It must leave through the top")
        }
    }

    /// Each jellyfish keeps its place in the scene's lists: the near ones are sorted by their fixed
    /// radii, the distant ones keep their lane order.
    private static func ownLight() throws {
        var flashes = 0, flashing = 0, total = 0, caught = 0, seconds = 0.0
        for frames in arrangements {
            for seed in UInt64(1)...6 {
                let sea = JellySea(frames: frames, seed: seed)
                let first = sea.scene(at: 0, surprises: false)
                var ever = Set<Int>(), lit = false, peak = 0.0, darkSince = 0.0
                for step in 0..<2_400 {
                    let t = Double(step) / 4
                    let scene = sea.scene(at: t, surprises: false)
                    let all = scene.jellies + scene.far
                    let shining = all.indices.filter { all[$0].light > 0.01 }
                    try require(shining.count <= 1, "Jellyfish must take turns to flash")
                    try require(scene.lights.count == shining.count && zip(scene.lights, shining).allSatisfy { $0.glow == all[$1].glow },
                                "Every flashing jellyfish must light the water in its own colour")
                    if scene.jellies.contains(where: { $0.caught > 0.1 }) { caught += 1 }
                    for j in all where sea.details.contains(CGPoint(x: j.center.x, y: j.center.y + 0.4 * j.radius)) {
                        try require(j.light <= 0.3 + 1e-9, "A jellyfish's light must dim behind the clock")
                    }
                    if let i = shining.first {
                        if !lit {
                            try require(t - darkSince >= JellySea.flashGap.lowerBound - 0.5,
                                        "The water must stay dark 6 s or more between flashes")
                            lit = true
                            peak = 0
                            flashes += 1
                        }
                        peak = max(peak, all[i].light)
                        ever.insert(i)
                    } else if lit {
                        try require(peak > 0.99, "Every flash must reach full strength")
                        lit = false
                        darkSince = t
                    }
                }
                flashing += ever.count
                total += first.jellies.count + first.far.count
                seconds += 600
            }
        }
        try require(caught > 0, "Jellyfish near a flash must catch its light")
        try require(seconds / Double(flashes) <= 20, "A flash must come every 20 s or less on average, not every \(Int(seconds) / flashes) s")
        let share = Double(flashing) / Double(total)
        try require(share < 0.35, "No more than about a quarter of the jellyfish may make their own light, not \(Int(100 * share))%")
    }

    private static func require(_ condition: @autoclosure () -> Bool, _ message: String) throws {
        if !condition() { throw Failure.failed(message) }
    }

    private enum Failure: Error {
        case failed(String)
    }
}
