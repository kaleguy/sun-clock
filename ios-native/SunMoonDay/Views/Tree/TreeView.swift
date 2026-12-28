import SwiftUI

/// Draws the watch's tree at a given share of its full growth.
///
/// Every part is built once, in millimetres. Growth only moves the parts, as
/// the carriage does on the watch: the boughs slide along their arcs out of
/// the trunk, the shoot rises from its top, and the trunk and roots stay put.
struct TreeView: View, Animatable {
    /// 0 is the tree withdrawn, 1 is full height.
    var growth: Double
    var palette: TreePalette
    /// Off to study the wood on its own.
    var showLeaves = true
    /// Where the light falls from, and how much of it is daylight.
    var light = TreeLight()

    var animatableData: Double {
        get { growth }
        set { growth = newValue }
    }

    private static let parts = WatchTree.parts.map(DrawnPart.init)
    private static let roots = DrawnPart.woodPath(WatchTree.roots)
    private static let sky = polygon(WatchTree.sky)

    private static func polygon(_ outline: [Double]) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: outline[0], y: outline[1]))
        for i in stride(from: 2, to: outline.count, by: 2) {
            path.addLine(to: CGPoint(x: outline[i], y: outline[i + 1]))
        }
        path.closeSubpath()
        return path
    }

    var body: some View {
        Canvas(rendersAsynchronously: true) { context, size in
            let radius = min(size.width, size.height) / 2
            let scale = radius / WatchTree.dialRadius
            // Millimetres to points: the hand axis at the centre, y up.
            let view = CGAffineTransform(a: scale, b: 0, c: 0, d: -scale, tx: size.width / 2, ty: size.height / 2)
            let folded = 1 - min(max(growth, 0), 1)
            let u = WatchTree.lift * folded
            // Beyond the watch's travel, the withdrawn crown also draws in
            // and sinks a little further, so the young tree is smaller.
            let sink = 1.6 * folded
            let shrink = 1 - 0.24 * folded
            // The light in millimetres, where y runs up.
            let beam = (x: Double(light.direction.dx), y: -Double(light.direction.dy))
            let wood = palette.woodShading(size, light: light)
            let shine = GraphicsContext.Shading.color(palette.shine(light))
            let crownFold = CGAffineTransform(translationX: 0, y: (-3 - u) * (1 - shrink) - sink)
                .scaledBy(x: shrink, y: shrink)
                // The crown is drawn in from the watch's proportions, more
                // at the sides than the top, so it is round and leaves an
                // even margin inside the ring for the sun.
                .concatenating(CGAffineTransform(scaleX: 0.88, y: 0.97))


            // The heart of the crown and its reach, wherever growth has put
            // them, so a small tree is lit across its own width just as a
            // full one is.
            let crown = CGPoint(x: 0, y: 5.5 - u).applying(crownFold).applying(view)
            let crownReach = (4.2 + 8.6 * (1 - folded)) * scale

            // The boughs and shoot stop at the earth's surface.
            context.drawLayer { layer in
                layer.clip(to: Self.sky.applying(view))
                for part in Self.parts {
                    let placed = part.source.motion(u: u).concatenating(crownFold).concatenating(view)
                    layer.fill(part.wood.applying(placed), with: wood)
                    layer.fill(DrawnPart.shinePath(part.source.wood, light: beam).applying(placed), with: shine)

                    guard showLeaves else { continue }
                    let drop = size.height * 0.003
                    layer.fill(
                        // The shadow falls away from the light.
                        part.allLeaves.applying(placed).applying(CGAffineTransform(
                            translationX: -light.direction.dx * drop * 1.2, y: -light.direction.dy * drop * 1.2
                        )),
                        with: .color(palette.leafShadow)
                    )
                    for tone in 0..<3 {
                        layer.fill(part.leaves[tone].applying(placed), with: palette.leafShading(crown: crown, reach: crownReach, tone: tone, light: light))
                    }
                }
            }

            // The trunk stands in front of the boughs and the roots run out
            // from its foot. A dark line round each strand gives the wood its
            // grain.
            let grain = StrokeStyle(lineWidth: max(0.5, scale * 0.07), lineJoin: .round)
            // Roots first, so their bases are tucked under the trunk and
            // each one seems to run out of it.
            let roots = Self.roots.applying(view)
            context.fill(roots, with: wood)
            context.stroke(roots, with: .color(palette.woodDark.opacity(0.45)), style: grain)
            context.fill(DrawnPart.shinePath(WatchTree.roots, light: beam).applying(view), with: shine)

            let strands = WatchTree.trunk(u: u + sink)
            let trunk = DrawnPart.woodPath(strands).applying(view)
            context.fill(trunk, with: wood)
            context.stroke(trunk, with: .color(palette.woodDark.opacity(0.55)), style: grain)
            context.fill(DrawnPart.shinePath(strands, light: beam).applying(view), with: shine)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Parts as paths

/// A part's shapes as paths in millimetres, ready to be placed.
private struct DrawnPart {
    let source: WatchPart
    let wood: Path
    let leaves: [Path]
    let allLeaves: Path

    init(_ part: WatchPart) {
        source = part

        var wood = Path()
        for line in part.wood { Self.append(line, to: &wood) }
        for outline in part.outlines where outline.count >= 6 {
            wood.move(to: CGPoint(x: outline[0], y: outline[1]))
            for i in stride(from: 2, to: outline.count, by: 2) {
                wood.addLine(to: CGPoint(x: outline[i], y: outline[i + 1]))
            }
            wood.closeSubpath()
        }
        self.wood = wood

        var leaves = [Path(), Path(), Path()]
        for (index, leaf) in part.leaves.enumerated() {
            Self.append(leaf, to: &leaves[(index * 7) % 3])
        }
        self.leaves = leaves
        var all = Path()
        for path in leaves { all.addPath(path) }
        allLeaves = all
    }

    /// A narrow highlight along the side of each line of wood that faces the
    /// light.
    static func shinePath(_ lines: [[WoodPoint]], light: (x: Double, y: Double)) -> Path {
        var path = Path()
        for line in lines where line.count >= 3 {
            var lit: [WoodPoint] = []
            for i in line.indices {
                let a = line[max(0, i - 1)], b = line[min(line.count - 1, i + 1)]
                let length = max(0.0001, hypot(b.x - a.x, b.y - a.y))
                var nx = -(b.y - a.y) / length, ny = (b.x - a.x) / length
                // Slides across the middle where the wood runs with the
                // light, so the highlight never jumps from side to side.
                let facing = max(-1, min(1, (nx * light.x + ny * light.y) * 4))
                nx *= facing; ny *= facing
                // Fades in and out so the highlight does not run off the ends.
                let t = Double(i) / Double(line.count - 1)
                let fade = min(1, min(t, 1 - t) * 5)
                let w = line[i].w
                lit.append(WoodPoint(x: line[i].x + nx * w * 0.2, y: line[i].y + ny * w * 0.2, w: w * 0.30 * fade + 0.004))
            }
            append(lit, to: &path)
        }
        return path
    }

    static func woodPath(_ lines: [[WoodPoint]]) -> Path {
        var path = Path()
        for line in lines { append(line, to: &path) }
        return path
    }

    /// A line of wood as a closed outline: the two sides offset by half the
    /// width, with rounded ends.
    private static func append(_ line: [WoodPoint], to path: inout Path) {
        guard line.count >= 2 else { return }
        var left: [CGPoint] = []
        var right: [CGPoint] = []

        for i in line.indices {
            let a = line[max(0, i - 1)], b = line[min(line.count - 1, i + 1)]
            let length = max(0.0001, hypot(b.x - a.x, b.y - a.y))
            let nx = -(b.y - a.y) / length, ny = (b.x - a.x) / length
            let half = line[i].w / 2
            left.append(CGPoint(x: line[i].x + nx * half, y: line[i].y + ny * half))
            right.append(CGPoint(x: line[i].x - nx * half, y: line[i].y - ny * half))
        }

        func cap(_ from: CGPoint, _ to: CGPoint, at point: WoodPoint, towards next: WoodPoint, path: inout Path) {
            let length = max(0.0001, hypot(next.x - point.x, next.y - point.y))
            let dx = (point.x - next.x) / length, dy = (point.y - next.y) / length
            let r = point.w / 2 * 1.33
            path.addQuadCurve(to: to, control: CGPoint(x: point.x + dx * r, y: point.y + dy * r))
        }

        path.move(to: left[0])
        for point in left.dropFirst() { path.addLine(to: point) }
        cap(left[left.count - 1], right[right.count - 1], at: line[line.count - 1], towards: line[line.count - 2], path: &path)
        for point in right.dropLast().reversed() { path.addLine(to: point) }
        cap(right[0], left[0], at: line[0], towards: line[1], path: &path)
        path.closeSubpath()
    }

    private static func append(_ leaf: WatchLeaf, to path: inout Path) {
        let dx = cos(leaf.heading), dy = sin(leaf.heading)
        let anchor = CGPoint(x: leaf.x, y: leaf.y)
        let tip = CGPoint(x: leaf.x + dx * leaf.length, y: leaf.y + dy * leaf.length)
        let along = leaf.length * 0.45, belly = leaf.length * 0.42
        let mid = CGPoint(x: leaf.x + dx * along, y: leaf.y + dy * along)

        path.move(to: anchor)
        path.addQuadCurve(to: tip, control: CGPoint(x: mid.x - dy * belly, y: mid.y + dx * belly))
        path.addQuadCurve(to: anchor, control: CGPoint(x: mid.x + dy * belly, y: mid.y - dx * belly))
        path.closeSubpath()
    }
}

// MARK: - Colour

/// Brown wood under a green canopy.
struct TreePalette {
    var woodLight = Color(red: 0.60, green: 0.41, blue: 0.25)
    var woodMid = Color(red: 0.44, green: 0.28, blue: 0.16)
    var woodDark = Color(red: 0.27, green: 0.16, blue: 0.09)
    var woodShine = Color(red: 0.90, green: 0.70, blue: 0.48).opacity(0.5)

    var leafShadow = Color(red: 0.05, green: 0.18, blue: 0.06).opacity(0.35)

    /// Three ramps of green, each running light at the heart of the canopy to
    /// deep at its edge. Leaves are dealt between them so the canopy has
    /// texture instead of reading as one flat sheet.
    var leafTones: [[Color]] = [
        [Color(red: 0.76, green: 0.88, blue: 0.40), Color(red: 0.45, green: 0.68, blue: 0.24), Color(red: 0.19, green: 0.42, blue: 0.15)],
        [Color(red: 0.62, green: 0.81, blue: 0.33), Color(red: 0.34, green: 0.59, blue: 0.21), Color(red: 0.13, green: 0.35, blue: 0.12)],
        [Color(red: 0.87, green: 0.93, blue: 0.50), Color(red: 0.53, green: 0.74, blue: 0.28), Color(red: 0.25, green: 0.48, blue: 0.17)],
    ]

    private static let nightWood = Color(red: 0.10, green: 0.09, blue: 0.14)
    private static let nightLeaf = Color(red: 0.06, green: 0.19, blue: 0.22)
    private static let warmWood = Color(red: 0.88, green: 0.50, blue: 0.24)
    private static let warmLeaf = Color(red: 1.0, green: 0.80, blue: 0.38)
    private static let moonShine = Color(red: 0.74, green: 0.82, blue: 0.96)
    private static let warmShine = Color(red: 1.0, green: 0.70, blue: 0.38)

    /// Lit from the side the light is on and falling into shade across the
    /// tree; dimmer and cooler by night, warmer while the sun is low.
    private static let sunLeaf = Color(red: 0.96, green: 0.98, blue: 0.62)
    private static let shadeLeaf = Color(red: 0.04, green: 0.20, blue: 0.10)
    private static let shadeWood = Color(red: 0.13, green: 0.07, blue: 0.04)

    func woodShading(_ size: CGSize, light: TreeLight) -> GraphicsContext.Shading {
        let night = 0.45 * (1 - light.day)
        // A short run, so the trunk itself goes from lit to shaded across
        // its width and the roots on the far side lie in shade.
        let reach = min(size.width, size.height) * 0.17
        let centre = CGPoint(x: size.width / 2, y: size.height * 0.62)
        return .linearGradient(
            Gradient(colors: [
                woodLight.mixed(with: woodShine.opacity(1), 0.35 * light.day)
                    .mixed(with: Self.warmWood, 0.6 * light.warmth).mixed(with: Self.nightWood, night),
                woodMid.mixed(with: Self.nightWood, night),
                woodDark.mixed(with: Self.shadeWood, 0.5).mixed(with: Self.nightWood, night),
            ]),
            startPoint: CGPoint(x: centre.x + light.direction.dx * reach, y: centre.y + light.direction.dy * reach),
            endPoint: CGPoint(x: centre.x - light.direction.dx * reach, y: centre.y - light.direction.dy * reach)
        )
    }

    func shine(_ light: TreeLight) -> Color {
        Self.moonShine.mixed(with: woodShine, light.day)
            .mixed(with: Self.warmShine, 0.7 * light.warmth)
            .opacity(0.25 + 0.45 * light.day)
    }

    /// Brightest on the side of the canopy that faces the light and deep
    /// green on the far side, so the lit side follows the sun round.
    func leafShading(crown: CGPoint, reach: Double, tone: Int, light: TreeLight) -> GraphicsContext.Shading {
        let night = 0.5 * (1 - light.day)
        let tones = leafTones[tone % leafTones.count]
        return .radialGradient(
            Gradient(stops: [
                .init(color: tones[0].mixed(with: Self.sunLeaf, 0.35 * light.day)
                    .mixed(with: Self.warmLeaf, 0.6 * light.warmth).mixed(with: Self.nightLeaf, night), location: 0),
                .init(color: tones[1].mixed(with: Self.nightLeaf, night), location: 0.5),
                .init(color: tones[2].mixed(with: Self.shadeLeaf, 0.45).mixed(with: Self.nightLeaf, night), location: 1),
            ]),
            center: CGPoint(x: crown.x + light.direction.dx * reach * 0.8, y: crown.y + light.direction.dy * reach * 0.8),
            startRadius: reach * 0.1,
            endRadius: reach * 1.75
        )
    }
}

/// The light on the tree: the sun by day, the moon by night.
struct TreeLight {
    /// Unit vector from the tree towards the light, in view coordinates.
    var direction = CGVector(dx: -0.6, dy: -0.8)
    /// 0 at night, 1 in full daylight.
    var day = 1.0

    /// Peaks while the sun is low, at dawn and dusk.
    var warmth: Double { 4 * day * (1 - day) }
}
