import SwiftUI

/// The Sun with Earth's yearly orbit around it, the four season markers and a
/// star field behind them.
struct OrbitView: View {
    let orbitAngle: Double
    let sky: Sky
    let isSouthernHemisphere: Bool

    var onTapSun: () -> Void

    private let viewSize = Dial.orbitViewSize

    /// The orbit view is a crop of the original 800×800 artboard, so the Sun
    /// keeps the same coordinates the stars were generated against.
    private var origin: CGPoint {
        CGPoint(x: Dial.center - viewSize / 2, y: Dial.center - viewSize / 2)
    }

    private var sunCenter: CGPoint { CGPoint(x: Dial.center, y: Dial.center) }

    private var earthPosition: CGPoint {
        polarToCartesian(sunCenter, radius: Dial.orbitRadius, angle: orbitAngle)
    }

    var body: some View {
        GeometryReader { geometry in
            let scale = geometry.size.width / viewSize

            ZStack {
                Canvas { context, _ in
                    context.scaleBy(x: scale, y: scale)
                    context.translateBy(x: -origin.x, y: -origin.y)

                    StarField.draw(in: &context, starOpacity: sky.starOpacity)
                    drawOrbit(in: &context)
                    drawSeasonLabels(in: &context)
                    drawSun(in: &context)
                    drawEarth(in: &context)
                }

                Color.clear
                    .frame(width: (Dial.sunRadius + 8) * 2 * scale,
                           height: (Dial.sunRadius + 8) * 2 * scale)
                    .contentShape(Circle())
                    .onTapGesture(perform: onTapSun)
                    .position(
                        x: (sunCenter.x - origin.x) * scale,
                        y: (sunCenter.y - origin.y) * scale
                    )
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }

    // MARK: - Drawing

    private func drawOrbit(in context: inout GraphicsContext) {
        let r = Dial.orbitRadius
        context.stroke(
            Path(ellipseIn: CGRect(x: sunCenter.x - r, y: sunCenter.y - r, width: r * 2, height: r * 2)),
            with: .color(sky.orbitRingColor),
            lineWidth: 1.5
        )
    }

    private struct SeasonLabel {
        var title: String
        var date: String
        var point: CGPoint
        var alignment: HorizontalAlignment
        var dateOffset: CGFloat
    }

    /// Season names are swapped in the Southern Hemisphere so the label matches
    /// what the local sky is doing.
    private var seasonLabels: [SeasonLabel] {
        let offset: CGFloat = 24
        let south = isSouthernHemisphere
        return [
            SeasonLabel(
                title: south ? "Summer" : "Winter", date: "Dec 21",
                point: CGPoint(x: Dial.center, y: Dial.center + Dial.orbitRadius + offset),
                alignment: .center, dateOffset: 22
            ),
            SeasonLabel(
                title: south ? "Winter" : "Summer", date: "Jun 21",
                point: CGPoint(x: Dial.center, y: Dial.center - Dial.orbitRadius - offset + 4),
                alignment: .center, dateOffset: -18
            ),
            SeasonLabel(
                title: south ? "Spring" : "Autumn", date: "Sep 22",
                point: CGPoint(x: Dial.center + Dial.orbitRadius + offset, y: Dial.center + 8),
                alignment: .leading, dateOffset: 22
            ),
            SeasonLabel(
                title: south ? "Autumn" : "Spring", date: "Mar 20",
                point: CGPoint(x: Dial.center - Dial.orbitRadius - offset, y: Dial.center + 8),
                alignment: .trailing, dateOffset: 22
            ),
        ]
    }

    private func drawSeasonLabels(in context: inout GraphicsContext) {
        for label in seasonLabels {
            context.drawBaselineText(
                label.title,
                at: label.point,
                size: 24,
                color: sky.seasonLabelColor,
                alignment: label.alignment
            )
            context.drawBaselineText(
                label.date,
                at: CGPoint(x: label.point.x, y: label.point.y + label.dateOffset),
                size: 16,
                color: sky.seasonDateColor,
                alignment: label.alignment
            )
        }
    }

    private func drawSun(in context: inout GraphicsContext) {
        let sunYellow = Color(red: 0xF5 / 255, green: 0xC8 / 255, blue: 0x42 / 255)
        let glowRadius = Dial.sunRadius * 2.5

        context.fill(
            Path(ellipseIn: CGRect(
                x: sunCenter.x - glowRadius, y: sunCenter.y - glowRadius,
                width: glowRadius * 2, height: glowRadius * 2
            )),
            with: .radialGradient(
                Gradient(stops: [
                    .init(color: sunYellow.opacity(0.6), location: 0),
                    .init(color: sunYellow.opacity(0.15), location: 0.5),
                    .init(color: sunYellow.opacity(0), location: 1),
                ]),
                center: sunCenter,
                startRadius: 0,
                endRadius: glowRadius
            )
        )

        let r = Dial.sunRadius
        context.fill(
            Path(ellipseIn: CGRect(x: sunCenter.x - r, y: sunCenter.y - r, width: r * 2, height: r * 2)),
            with: .color(sunYellow)
        )
        let ringRadius = r + 8
        context.stroke(
            Path(ellipseIn: CGRect(
                x: sunCenter.x - ringRadius, y: sunCenter.y - ringRadius,
                width: ringRadius * 2, height: ringRadius * 2
            )),
            with: .color(sunYellow.opacity(0.2)),
            lineWidth: 4
        )
    }

    /// Earth as a small marker on the orbit: ocean, a landmass sweep and two
    /// continents.
    private func drawEarth(in context: inout GraphicsContext) {
        let p = earthPosition
        let r: CGFloat = 18
        let disc = CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)
        let green = Color(red: 0x2E / 255, green: 0x7D / 255, blue: 0x32 / 255)

        context.fill(
            Path(ellipseIn: disc),
            with: .color(Color(red: 0x1A / 255, green: 0x52 / 255, blue: 0x76 / 255))
        )
        context.stroke(Path(ellipseIn: disc), with: .color(EarthDialView.earthBlue), lineWidth: 1.5)

        // Tilted landmass outline.
        let land = Path(ellipseIn: CGRect(x: -7, y: -16, width: 14, height: 32))
        let tilt = CGAffineTransform(translationX: p.x, y: p.y).rotated(by: -20 * .pi / 180)
        context.stroke(land.applying(tilt), with: .color(green), lineWidth: 1.5)

        context.fill(
            Path(ellipseIn: CGRect(x: p.x + 5 - 8, y: p.y - 4 - 5, width: 16, height: 10)),
            with: .color(green.opacity(0.6))
        )
        context.fill(
            Path(ellipseIn: CGRect(x: p.x - 6 - 6, y: p.y + 6 - 4, width: 12, height: 8)),
            with: .color(green.opacity(0.5))
        )
    }
}
