import CoreGraphics
import Foundation

/// The watch's tree, part for part, in millimetres with the hand axis at the
/// origin and +y up.
///
/// It is a mechanism, not a drawing. The roots are fixed. Five pairs
/// of boughs are arcs of circles: each is driven along its own arc by a
/// pinion, so as the carriage rises the bough slides out of the trunk and
/// curves away as it goes. A young shoot rises out of the top of the trunk at
/// twice the carriage's speed. The boughs and shoot are the design's own
/// geometry (watch-01/design/source/geo.py); the trunk and roots are drawn
/// for the app.
enum WatchTree {
    /// How far the carriage drops when the tree is fully withdrawn.
    static let lift = 5.0
    static let dialRadius = 17.4

    /// Back to front: the shoot, then the boughs from the innermost pair
    /// outward. The trunk, the ground and the roots are drawn over them.
    static let parts: [WatchPart] = {
        var parts = [shoot()]
        for spec in boughSpecs {
            parts.append(bough(spec, side: 1))
            parts.append(bough(spec, side: -1))
        }
        return parts
    }()

    // MARK: - Trunk

    /// The trunk is a sheaf of strands, like the fluting on the watch. Their
    /// feet stay planted in the roots; their tips ride on the carriage, so the
    /// trunk lengthens as the tree grows and the boughs always spring from
    /// its top.
    static func trunk(u: Double) -> [[WoodPoint]] {
        let count = 9
        var strands: [[WoodPoint]] = []
        for i in 0..<count {
            let f = Double(i) / Double(count - 1) * 2 - 1
            let wobble = noise(Double(i) * 3.1)
            // The middle strands stand tallest; the outer ones stop lower and
            // lean out, towards the boughs they hand over to.
            let top = 3.6 - 2.3 * f * f + (wobble - 0.5) * 0.7 - u
            // Each strand ends in a toe: at the foot it turns outwards, the
            // outer strands almost level and the middle ones straight down,
            // and thins to a point lying along the roots beneath it. That is
            // what joins trunk to roots without a blunt end.
            let base = -7.9 - 0.5 * (1 - f * f)
            let lean = f * 80 * Double.pi / 180
            let toeSteps = 14
            var toe: [WoodPoint] = []
            var x = f * 2.9, y = base
            for step in 1...toeSteps {
                let q = Double(step) / Double(toeSteps)
                let angle = lean * pow(q, 0.7) + 0.12 * sin(q * 5 + Double(i) * 2.3)
                let stride = (2.3 + 0.9 * wobble) / Double(toeSteps)
                x += sin(angle) * stride
                y -= cos(angle) * stride
                toe.append(WoodPoint(x: x, y: y, w: 1.25 * pow(1 - q, 0.8) + 0.08))
            }
            var strand: [WoodPoint] = toe.reversed()
            let steps = 28
            for step in 0...steps {
                let t = Double(step) / Double(steps)
                let waist = smooth(t / 0.32)
                let fan = smooth((t - 0.72) / 0.28)
                var x = f * (2.9 * (1 - waist) + 1.75 * waist) + f * 1.0 * fan
                x += 0.16 * sin(t * 4.2 + Double(i) * 1.9) * waist
                let w = (1.25 - 0.3 * waist) * (1 - 0.72 * smooth((t - 0.74) / 0.26))
                strand.append(WoodPoint(x: x, y: base + (top - base) * t, w: w))
            }
            strands.append(strand)
        }
        return strands
    }

    // MARK: - Roots

    /// Roots that wander like real ones. Each swells out of the foot of the
    /// trunk, snakes from side to side as it thins, and splits in Y forks
    /// where both arms bend away from each other; the arms split once more
    /// into fine rootlets. They come in matched pairs, each side with its own
    /// wander, so the tree stays balanced without being mirrored.
    static let roots: [[WoodPoint]] = {
        var lines: [[WoodPoint]] = []
        // Lean from straight down in degrees, length, how far it curls up.
        let plan: [(Double, Double, Double)] = [
            (84, 11.2, 0.30), (71, 11.6, 0.22), (58, 11.0, 0.12), (45, 10.0, 0.04),
            (32, 9.0, -0.04), (20, 7.8, -0.06), (8, 6.8, 0.0),
        ]
        for (index, (lean, length, curl)) in plan.enumerated() {
            for side in [1.0, -1.0] {
                let seed = Double(index) * 7.3 + side * 1.7
                grow(
                    root: (x: side * (2.6 - 0.35 * Double(index)), y: -7.7 - 0.32 * Double(index)),
                    heading: (lean + (noise(seed) - 0.5) * 8) * .pi / 180,
                    side: side,
                    length: length * (0.90 + 0.2 * noise(seed + 2)),
                    curl: curl, width: 0.72 - 0.035 * Double(index),
                    depth: 0, seed: seed, into: &lines
                )
            }
        }
        grow(root: (0, -9.7), heading: 0.05, side: 1, length: 5.6, curl: 0, width: 0.5, depth: 0, seed: 91, into: &lines)
        return lines
    }()

    /// `heading` is measured from straight down, outward on the root's side.
    private static func grow(root start: (x: Double, y: Double), heading: Double, side: Double, length: Double, curl: Double, width: Double, depth: Int, seed: Double, into lines: inout [[WoodPoint]]) {
        let steps = max(12, Int(length * 4))
        let stride = length / Double(steps)
        var x = start.x, y = start.y
        var line: [WoodPoint] = []

        // Where it forks: fewer times the finer it is.
        let forks: [Double] = [[0.26, 0.48, 0.70], [0.34, 0.64], []][min(depth, 2)]
        // A slow snaking, one to two full bends along the root, plus a finer
        // wobble. Both grow towards the tip, where a root is free to stray.
        let bends = 1.0 + 1.1 * noise(seed + 9)
        let swing = (0.34 + 0.30 * noise(seed + 4)) * (noise(seed + 6) < 0.5 ? -1.0 : 1.0)
        let phase = noise(seed + 5) * 6.28
        // Each fork knocks the parent the other way, making a Y, not a twig.
        var kink = 0.0

        for step in 0...steps {
            let t = Double(step) / Double(steps)
            // Swollen where it leaves the trunk, then a long even taper.
            let buttress = depth == 0 ? 1 + 0.7 * exp(-t * 10) : 1
            let w = width * buttress * pow(1 - t, 1.1) + 0.04
            line.append(WoodPoint(x: x, y: y, w: w))

            var angle = heading + curl * 1.6 * t * t + kink
            angle += swing * sin(t * 6.28 * bends + phase) * (0.35 + 0.65 * t)
            angle += 0.10 * sin(t * 31 + phase * 3) * t
            // Roots stay in the earth: none turns far back towards the sky.
            angle = min(max(angle, -0.5), depth == 0 ? 1.75 : 2.0)

            for (n, at) in forks.enumerated() where step == Int(at * Double(steps)) {
                let away = (n + depth + Int(seed * 3)) % 2 == 0 ? 1.0 : -1.0
                let turn = away * (0.42 + 0.3 * noise(seed + Double(n) * 3.3))
                kink -= turn * 0.38
                grow(
                    root: (x, y), heading: angle + turn, side: side,
                    length: length * (1 - t) * (0.62 + 0.3 * noise(seed + Double(n))),
                    curl: curl * 0.5 + turn * 0.3, width: w * 0.72,
                    depth: depth + 1, seed: seed * 1.7 + Double(n) * 11.1 + 3, into: &lines
                )
            }

            x += side * sin(angle) * stride
            y -= cos(angle) * stride
        }
        lines.append(line)
    }

    /// The dark earth the roots lie on. The boughs are never drawn below its
    /// surface, which is what hides their tails when they are withdrawn.
    static let ground: [Double] = {
        var outline: [Double] = []
        for i in 0...36 {
            let x = -18 + Double(i)
            outline += [x, -8.9 - 1.9 * (x / 17) * (x / 17)]
        }
        outline += [18, -18, -18, -18]
        return outline
    }()

    /// Everything above the earth: the same surface, closed over the top.
    static let sky: [Double] = {
        var outline = Array(ground.dropLast(4))
        outline += [18, 18, -18, 18]
        return outline
    }()

    private static func smooth(_ x: Double) -> Double {
        let t = min(max(x, 0), 1)
        return t * t * (3 - 2 * t)
    }

    // MARK: - Boughs

    private struct BoughSpec {
        let k: Int
        /// Height of the arc's centre.
        let y0: Double
        /// Angular extent of the bough along its arc, in degrees.
        let tail: Double
        let tip: Double
        /// Body width, and the outer radius of the arc.
        let width: Double
        let outer: Double
        /// The arc's centre, to the right of the trunk.
        let centreX: Double
        /// Degrees the bough turns for the full lift of the carriage.
        let travel: Double
        /// Where the teeth end; the body tapers from a little past here.
        let slideEnd: Double
        /// The left-hand twin is cut a little shorter.
        let mirrorCut: Double
        /// The two widest arcs take their twigs at plain shares of the length.
        let wide: Bool
    }

    private static let boughSpecs: [BoughSpec] = [
        BoughSpec(k: 1, y0: -3.0, tail: -0.194, tip: 22.6, width: 0.565, outer: 43.645, centreX: 44.053, travel: 9.144, slideEnd: 10.612, mirrorCut: 2, wide: true),
        BoughSpec(k: 2, y0: -3.0, tail: -0.444, tip: 56.8, width: 0.62, outer: 18.54, centreX: 18.85, travel: 23.98, slideEnd: 27.532, mirrorCut: 2, wide: true),
        BoughSpec(k: 3, y0: -3.1, tail: -0.13, tip: 96.0, width: 0.64, outer: 11.92, centreX: 12.163, travel: 41.27, slideEnd: 47.489, mirrorCut: 3, wide: false),
        BoughSpec(k: 4, y0: -3.3, tail: 1.479, tip: 138.4, width: 0.64, outer: 8.56, centreX: 8.742, travel: 63.3, slideEnd: 73.822, mirrorCut: 3, wide: false),
        BoughSpec(k: 5, y0: -3.7, tail: 6.838, tip: 174.8, width: 0.545, outer: 6.305, centreX: 6.456, travel: 93.255, slideEnd: 112.527, mirrorCut: 2, wide: false),
    ]

    /// Twigs: share of the way along, which side, and length.
    private static func twigs(for k: Int) -> [(Double, Double, Double)] {
        switch k {
        case 5: return [(0.50, 1, 2.4), (0.62, 1, 3.6), (0.72, -1, 2.0), (0.80, 1, 3.3), (0.88, -1, 2.2), (0.94, 1, 2.2)]
        case 4: return [(0.54, 1, 2.6), (0.63, -1, 3.3), (0.71, 1, 3.3), (0.80, -1, 3.5), (0.87, 1, 2.8), (0.94, -1, 2.2)]
        default: return [(0.54, 1, 2.5), (0.64, -1, 3.0), (0.72, 1, 3.2), (0.81, -1, 3.1), (0.88, 1, 2.6), (0.94, -1, 1.9)]
        }
    }

    /// A point on the bough's arc: `d` degrees round from the trunk.
    private static func arcPoint(_ spec: BoughSpec, radius: Double, _ d: Double) -> (Double, Double) {
        let a = d * .pi / 180
        return (spec.centreX - radius * cos(a), spec.y0 + radius * sin(a))
    }

    /// Minimum thickness anywhere on a part.
    private static let rim = 0.095

    private static func bough(_ spec: BoughSpec, side: Int) -> WatchPart {
        let tip = spec.tip - (side > 0 ? 0 : spec.mirrorCut)
        let keep = min(max(spec.slideEnd + 4, 0), tip - 3)

        var body: [WoodPoint] = []
        for i in 0..<90 {
            let d = spec.tail + (tip - spec.tail) * Double(i) / 89
            let t = max(0, (d - keep) / (tip - keep))
            let w = (spec.width - rim) * (1 - t) + 0.20 * t
            let (x, y) = arcPoint(spec, radius: spec.outer - w / 2, d)
            body.append(WoodPoint(x: x, y: y, w: w))
        }
        let coarse = (0..<45).map { body[Int(Double($0) * 89 / 44)] }

        let placed = twigs(for: spec.k).map { (u, d, e) -> (Double, Double, Double) in
            spec.wide ? (u, d, e) : ((u * (tip - 24) + 24 - spec.tail) / (tip - spec.tail), d, e)
        }
        // The app's crown is fuller than the watch's: each twig gets a
        // shorter partner on the other side of the bough, a little lower.
        let partners = placed.compactMap { (u, d, e) -> (Double, Double, Double)? in
            u - 0.045 > 0.42 ? (u - 0.045, -d, e * 0.82) : nil
        }
        let (twigWood, leaves) = decorate(coarse, seed: spec.k + (side > 0 ? 0 : 5), twigs: placed + partners, leavesFrom: 0.50)

        var part = WatchPart(wood: [body] + twigWood, leaves: leaves)
        part.pivot = CGPoint(x: spec.centreX, y: spec.y0)
        part.turn = spec.travel
        part.drop = 1
        if side < 0 { part.mirror() }
        return part
    }

    // MARK: - Shoot

    private static func shoot() -> WatchPart {
        var stem: [WoodPoint] = []
        for i in 0..<30 {
            let y = 11 + 3.4 * Double(i) / 29
            stem.append(WoodPoint(
                x: 0.12 * sin((y - 11) * 1.2), y: y,
                w: 0.34 + (0.17 - 0.34) * max(0, (y - 11) / 3.4)
            ))
        }
        // The line the shoot's twigs and leaves are placed along.
        var full: [WoodPoint] = []
        for i in 0..<45 {
            let t = Double(i) / 44
            let y = 3.4 + 11 * t
            let x = y > 11 ? 0.25 * sin(5 * t) * (t > 0.65 ? 1 : 0) : 0
            full.append(WoodPoint(x: x, y: y, w: 0.3))
        }
        let (twigWood, twigLeaves) = decorate(full, seed: 1, twigs: [(0.68, 1, 2.4), (0.74, -1, 2.4), (0.86, 1, 1.7)], leavesFrom: 0.66)

        // The shoot is a fork of two young stems that meet below the tip.
        let post = 1.415 - 0.08 * 8 / 2 - rim
        var outlines: [[Double]] = [
            [0.42, -3.3, post, -3.3, post, 3.2, 0.42, 3.2],
            [0.42, 3.0, 0.70, 3.0, 0.70, 10.45, 0.42, 10.45],
            [0.42, 9.6, 0.70, 9.6, 0.70, 10.4, 0.17, 11.3, -0.17, 11.3, -0.17, 11.0, 0.42, 10.4],
        ]
        outlines += outlines.map { mirrored($0) }

        // Leaves along the outside of the fork, so it reads as two young stems.
        var leaves = twigLeaves
        for j in 0..<6 {
            let y = 5.5 + 0.95 * Double(j)
            for m in [1.0, -1.0] where (j + (m > 0 ? 1 : 0)) % 2 == 1 {
                leaves.append(WatchLeaf(x: m * 0.66, y: y, heading: .pi / 2 - m * 0.85, length: 1.2))
                leaves.append(WatchLeaf(x: m * 0.66, y: y + 0.42, heading: .pi / 2 - m * 0.45, length: 1.1))
            }
        }

        var part = WatchPart(wood: [stem] + twigWood, outlines: outlines, leaves: leaves)
        part.drop = 2
        return part
    }

    // MARK: - Twigs and leaves

    /// Hangs the twigs and leaves of the approved sketch on a line of wood.
    private static func decorate(_ path: [WoodPoint], seed: Int, twigs: [(Double, Double, Double)], leavesFrom: Double) -> ([[WoodPoint]], [WatchLeaf]) {
        let n = path.count - 1
        func heading(_ q: [WoodPoint], _ i: Int) -> Double {
            let a = q[max(0, i - 1)], b = q[min(q.count - 1, i + 1)]
            return atan2(b.y - a.y, b.x - a.x)
        }

        var wood: [[WoodPoint]] = []
        var leaves: [WatchLeaf] = []

        for (u, d, e) in twigs {
            let i = Int(u * Double(n))
            let a = path[i]
            let h = heading(path, i) + d * (0.5 + 0.15 * noise(Double(seed) + u))
            var twig: [WoodPoint] = []
            for s in 0..<16 {
                let t = Double(s) / 15
                let x = e * t, y = -d * 0.12 * e * t * t
                twig.append(WoodPoint(
                    x: a.x + x * cos(h) - y * sin(h),
                    y: a.y + x * sin(h) + y * cos(h),
                    w: 0.34 + (0.15 - 0.34) * t
                ))
            }
            var k = 0
            for j in stride(from: 4, to: 15, by: 3) {
                leaves.append(WatchLeaf(x: twig[j].x, y: twig[j].y, heading: heading(twig, j) + (k % 2 == 1 ? 0.8 : -0.8), length: 1.37))
                k += 1
            }
            leaves.append(WatchLeaf(x: twig[15].x, y: twig[15].y, heading: heading(twig, 15), length: 1.37))
            wood.append(twig)
        }

        var k = 0
        for i in stride(from: Int(Double(n + 1) * leavesFrom), through: n, by: 3) {
            leaves.append(WatchLeaf(x: path[i].x, y: path[i].y, heading: heading(path, i) + (k % 2 == 1 ? 0.8 : -0.8), length: 1.44))
            k += 1
        }
        leaves.append(WatchLeaf(x: path[n].x, y: path[n].y, heading: heading(path, n), length: 1.44))

        return (wood, leaves)
    }

    private static func noise(_ i: Double) -> Double {
        let v = sin(i * 127.1 + 3.7) * 43758.5
        return v - floor(v)
    }

    private static func mirrored(_ outline: [Double]) -> [Double] {
        var out = outline
        for i in stride(from: 0, to: out.count, by: 2) { out[i] = -out[i] }
        return out
    }
}

/// A point on a line of wood: where it is, and how wide the wood is there.
struct WoodPoint {
    var x: Double
    var y: Double
    var w: Double
}

struct WatchLeaf {
    var x: Double
    var y: Double
    /// Direction the leaf points, in radians from the x axis.
    var heading: Double
    var length: Double
}

/// One flat part of the mechanism, drawn in its own frame at full growth,
/// with how it moves as the carriage drops.
struct WatchPart {
    var wood: [[WoodPoint]] = []
    /// Filled shapes, as flat lists of x, y pairs.
    var outlines: [[Double]] = []
    var leaves: [WatchLeaf] = []

    /// Boughs turn about the centre of their arc.
    var pivot: CGPoint = .zero
    /// Degrees turned over the full lift; the sign gives the direction.
    var turn: Double = 0
    /// How many times the carriage's drop the part moves down.
    var drop: Double = 0

    /// Where the part sits when the carriage is `u` below full.
    func motion(u: Double) -> CGAffineTransform {
        let angle = turn * u / WatchTree.lift * .pi / 180
        // Turn about the pivot, then drop with the carriage.
        return CGAffineTransform(translationX: pivot.x, y: pivot.y - drop * u)
            .rotated(by: angle)
            .translatedBy(x: -pivot.x, y: -pivot.y)
    }

    mutating func mirror() {
        wood = wood.map { $0.map { WoodPoint(x: -$0.x, y: $0.y, w: $0.w) } }
        outlines = outlines.map { line in
            var out = line
            for i in stride(from: 0, to: out.count, by: 2) { out[i] = -out[i] }
            return out
        }
        leaves = leaves.map { WatchLeaf(x: -$0.x, y: $0.y, heading: .pi - $0.heading, length: $0.length) }
        pivot.x = -pivot.x
        turn = -turn
    }
}
