import BonkCore
import Foundation

@MainActor
enum ToonChecks {
    static func run() async throws {
        try layouts()
        try story()
        try agentDrops()
        try countedDrops()
        try resting()
        print("Cat-and-mouse checks passed: the displays lie end to end along the floor with displays above and below joined at the nearer end of the main row, cage and bed on clear floor of one display (one past the main display's far edge when there is one), jar on the main display and the port on a display, every display has someone on it 15% of the time and across 60% of its width, the story starts 3 s in and loops in order with each scene 6-30 s long, everyone stays on the floor, the ball lands on the cat and the cat knocks the dog out with it, the dog breaks out and comes back in the cat's cap and the cage is shut and bolted again, the cat takes its cap back, the mouse gets away with a cookie, the cat pins the mouse and eats its cookie, the sneeze rolls the cat into the jar, a finished agent's cookie is fetched, two agents finishing at once drop two cookies, a world rebuilt for new displays drops no cookie the mouse already fetched and drops again one it hasn't, Reduce Motion shows everyone asleep")
    }

    private static let arrangements: [[CGRect]] = [
        [CGRect(x: 0, y: 0, width: 1_512, height: 982)],
        WhaleChecks.userFrames,
        [CGRect(x: 0, y: 0, width: 1_440, height: 900), CGRect(x: -560, y: 900, width: 2_560, height: 1_440)],
        [CGRect(x: 0, y: 0, width: 1_920, height: 1_080), CGRect(x: 1_920, y: 0, width: 1_920, height: 1_080),
         CGRect(x: -1_920, y: 0, width: 1_920, height: 1_080)],
        // A laptop under two monitors that sit side by side.
        [CGRect(x: 0, y: 0, width: 1_512, height: 982), CGRect(x: -1_511, y: 982, width: 2_560, height: 1_440),
         CGRect(x: 1_049, y: 982, width: 2_560, height: 1_440)],
        // A laptop under one wider monitor that sticks out further on the right.
        [CGRect(x: 0, y: 0, width: 1_512, height: 982), CGRect(x: -253, y: 982, width: 2_304, height: 1_296)]
    ]

    private static func layouts() throws {
        for frames in arrangements {
            let l = ToonLayout(screens: frames), u = l.unit, main = l.main
            let ds = ToonWorld.dogScale * u
            let cageBack = l.dogX + l.side * ToonLayout.cageBack * ds
            let spots: [(String, CGFloat)] = [("cage", cageBack), ("cage", l.cageEndX), ("bed", l.bedX - l.side * 76 * u),
                                              ("bed", l.bedX + l.side * 76 * u), ("jar", l.jarX)]
            let room = l.host(l.bedX) ?? .null
            for (name, x) in spots {
                let host = name == "jar" ? main : room
                try require(x > host.minX && x < host.maxX && l.host(x) == host,
                            "The \(name) must stand on the floor of \(name == "jar" ? "the main display" : "the bed's display")")
            }
            let along = spots.map { ($0.1 - main.midX) * l.side }
            try require(along == along.sorted(), "The cage, bed and jar must run in that order towards the port")
            // The cat teases the dog between the cage and its bed, and fakes its nap between the bed and the jar.
            try require((l.bedX - l.cageEndX) * l.side >= 178 * u - 0.01, "The cat needs room between the cage and its bed")
            // The curled cat's tail reaches 70 units back from where it naps, 189 units short of the jar.
            let napTail = l.jarX - l.side * 259 * u
            try require((napTail - l.bedX) * l.side > 70 * u, "The cat's nap spot must be clear of its bed")
            try require(ToonLayout.cageTop * ds < 0.3 * main.height, "The cage must stay low on the display")
            guard let portHost = l.host(l.portX), let portY = l.floorY(l.portX) else {
                throw Failure.failed("The port must be on a display")
            }
            try require(portHost.contains(CGPoint(x: l.portX, y: portY + 20 * u)), "The port must be visible")
            try require(l.floorY(l.dropX) != nil, "A parachute must land on a floor")
        }
        for frames in arrangements {
            let l = ToonLayout(screens: frames)
            let along = l.frames.sorted { $0.minX < $1.minX }
            try require(zip(along, along.dropFirst()).allSatisfy { $0.maxX == $1.minX },
                        "The displays must lie end to end along the floor")
            for frame in l.frames {
                try require(l.host(frame.minX + 1) == frame && l.host(frame.maxX - 1) == frame,
                            "The floor must cross the whole width of every display")
            }
        }
        for frames in arrangements[3...4] {
            let l = ToonLayout(screens: frames)
            try require(l.host(l.bedX) != l.main, "A display past the main one's far edge must get the cage and the bed")
        }
        // The monitor's middle is right of the laptop's, so the floor climbs at the laptop's right
        // end; the monitor's right end is nearer, so it is walked from there.
        let stacked = ToonLayout(screens: arrangements[5])
        try require(stacked.frames[1].minX == stacked.frames[0].maxX && stacked.mirrored[1] && !stacked.mirrored[0],
                    "A monitor above the laptop must join it at the nearer end and be walked the other way")
    }

    /// Plays the story twice round on every arrangement and checks what each scene leaves behind.
    private static func story() throws {
        for frames in arrangements {
            for seed in UInt64(1)...2 {
                let world = ToonWorld(layout: ToonLayout(screens: frames), seed: seed)
                let l = world.layout, u = l.unit
                var seen = Set<String>()
                var last = world.frame
                var scene = world.scene
                var cookiesAtStart = world.cookies
                var busy = [Double](repeating: 0, count: frames.count)
                // Which twentieths of each display's width someone has stood on.
                var crossed = l.frames.map { _ in Set<Int>() }
                try step(world, until: 340) { _ in
                    let f = world.frame
                    let feet = [f.cat.x, f.dog.x] + [f.mouse].compactMap { $0 }.filter { $0.alpha > 0 }.map(\.x)
                    for (i, frame) in l.frames.enumerated() {
                        let here = feet.filter { l.host($0) == frame }
                        guard !here.isEmpty else { continue }
                        busy[i] += 1.0 / 30
                        crossed[i].formUnion(here.map { Int(20 * ($0 - frame.minX) / frame.width) })
                    }
                    for x in [f.cat.x, f.dog.x] + [f.mouse?.x, f.ball?.x].compactMap({ $0 }) {
                        try require(x >= l.floorMinX && x <= l.floorMaxX && l.floorY(x) != nil, "Everyone must stay on the floor")
                    }
                    try require((f.ball?.lift ?? 0) < 230 * u && f.cat.lift < 30 * u, "The ball and the cat must stay below the clock")
                    switch scene {
                    case .fetch:
                        if f.cat.capPop > 0.5 { seen.insert("ball on cat") }
                    case .tease:
                        if f.dog.dizzy { seen.insert("dog knocked out") }
                        if f.cat.face == .laugh { seen.insert("cat laughs") }
                    case .jailbreak:
                        if f.gate > 0.95 && f.bolt > 0.95 { seen.insert("door open") }
                        if f.brawl != nil { seen.insert("fight") }
                    case .splat:
                        if f.cat.squash > 0.9 { seen.insert("cat hits wall") }
                    case .fakeNap:
                        if f.mouse?.pin != nil { seen.insert("mouse pinned") }
                        if f.cat.cookie && (f.cat.munch != 0) { seen.insert("cat eats") }
                    case .sneeze:
                        if f.cat.roll != nil { seen.insert("cat rolls") }
                        if f.drops.contains(where: { $0.from != nil && $0.taken }) { seen.insert("mouse takes popped cookie") }
                    default:
                        break
                    }
                    if world.scene != scene {
                        try ended(scene, last, world, cookiesAtStart)
                        scene = world.scene
                        cookiesAtStart = world.cookies
                    }
                    last = f
                }
                try require(busy.allSatisfy { $0 >= 0.15 * 340 }, "Every display must have someone on it 15% of the time")
                try require(crossed.allSatisfy { $0.count >= 12 }, "Someone must cross at least 60% of every display's width")
                let expected = ["ball on cat", "dog knocked out", "cat laughs", "door open", "fight", "cat hits wall",
                                "mouse pinned", "cat eats", "cat rolls", "mouse takes popped cookie"]
                for event in expected {
                    try require(seen.contains(event), "The story must include: \(event)")
                }
                let starts = world.log.filter { $0.scene != .nap && $0.scene != .delivery }
                try require(starts.first?.start == ToonWorld.opening, "The story must start \(ToonWorld.opening) s in")
                let order = starts.map(\.scene)
                let loop = order.indices.map { ToonWorld.story[$0 % ToonWorld.story.count] }
                try require(order == loop, "The scenes must follow the story in order")
                try require(order.count >= ToonWorld.story.count + 2, "The story must loop")
                for (a, b) in zip(world.log, world.log.dropFirst()) where ToonWorld.story.contains(a.scene) {
                    let length = b.start - a.start
                    try require(length >= 6 && length <= 30, "Each scene must take 6-30 s, not \(Int(length)) s")
                }
            }
        }
    }

    /// What a scene must leave behind, read from its last frame.
    private static func ended(_ scene: ToonWorld.Scene, _ f: ToonFrame, _ world: ToonWorld, _ cookies: Int) throws {
        let l = world.layout
        switch scene {
        case .fetch:
            try require(f.cat.ball && f.ball == nil, "The cat must end the fetch holding the ball")
            try require(f.mouse?.alpha == 0 && f.mouse?.layer == .behind, "The mouse must end the fetch hiding behind the dog")
            return
        case .tease:
            try require(f.ball?.inCage == true && f.dog.lying, "The ball must end up in the cage with the dog down")
            try require(f.mouse?.alpha == 0, "The mouse must still be hiding in the cage")
            return
        case .jailbreak:
            try require(f.gate == 0 && f.bolt == 0, "The mouse must shut and bolt the cage again")
            try require(world.capOnDog && f.dog.cap && !f.cat.cap, "The dog must keep the cat's cap")
        case .capBack:
            try require(!world.capOnDog && f.cat.cap && !f.dog.cap, "The cat must get its cap back")
        case .splat, .sneeze:
            try require(world.cookies == cookies - 1, "The mouse must get away with one cookie")
        case .fakeNap:
            try require(world.cookies == cookies - 1 && f.loose.isEmpty, "The cat must eat the cookie it put down")
        case .nap, .delivery:
            break
        }
        try require(f.cat.asleep && !f.cat.onFloor && f.dog.lying && f.dog.x == l.dogX && f.mouse == nil,
                    "Everyone must be back in place after the \(scene)")
    }

    /// A finished agent drops a cookie that the mouse fetches once a scene ends with everyone home.
    private static func agentDrops() throws {
        for frames in arrangements {
            let world = ToonWorld(layout: ToonLayout(screens: frames), seed: 4)
            try step(world, until: 6) { _ in world.agentsFinished([5], total: 1) }
            try require(world.drops.count == 1, "A finished agent must drop one cookie")
            var fetched = false
            try step(world, until: 90) { _ in
                world.agentsFinished([5], total: 1)
                if world.drops.allSatisfy(\.taken) { fetched = true }
            }
            try require(fetched, "The mouse must fetch the dropped cookie")
            try require(world.log.contains { $0.scene == .delivery }, "The mouse must go out for it")
        }
    }

    /// Finishes are counted: two at one time drop two cookies, and a world rebuilt for new displays
    /// starts from the old one's fetched count, so only the cookie not yet fetched drops again.
    private static func countedDrops() throws {
        let old = ToonWorld(layout: ToonLayout(screens: arrangements[0]), seed: 4)
        try step(old, until: 6) { _ in old.agentsFinished([5, 5], total: 2) }
        try require(old.drops.count == 2, "Two agents finishing at the same time must drop two cookies")
        try step(old, until: 90) { _ in old.agentsFinished([5, 5], total: 2) }
        try require(old.fetched == 2, "The mouse must fetch both cookies")
        let times: [Double] = [5, 5, 90.5]
        try step(old, until: 91) { _ in old.agentsFinished(times, total: 3) }
        try require(old.fetched == 2 && old.drops.contains { !$0.taken }, "The third cookie must still be falling")

        let new = ToonWorld(layout: ToonLayout(screens: arrangements[1]), seed: 4, fetched: old.fetched)
        new.agentsFinished(times, total: 3)
        new.advance(to: old.t)
        new.agentsFinished(times, total: 3)
        try require(new.drops.count == 1 && new.drops[0].t0 == new.t,
                    "A rebuilt world must drop again only the cookie the mouse hasn't fetched")
    }

    private static func resting() throws {
        let frame = ToonWorld.restingFrame(ToonLayout(screens: arrangements[0]))
        try require(frame.cat.asleep && frame.dog.lying && frame.mouse == nil && frame.gate == 0 && frame.ball?.inCage == true,
                    "Reduce Motion must show the cat and dog asleep and the cage shut")
    }

    private static func step(_ world: ToonWorld, until end: Double, _ each: (Double) throws -> Void = { _ in }) throws {
        var t = world.t
        while t < end - 1e-9 {
            t += 1.0 / 30
            world.advance(to: t)
            try each(t)
        }
    }

    private static func require(_ condition: @autoclosure () -> Bool, _ message: String) throws {
        if !condition() { throw Failure.failed(message) }
    }

    private enum Failure: Error {
        case failed(String)
    }
}
