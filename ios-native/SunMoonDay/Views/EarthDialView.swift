import SwiftUI

/// The 24-hour day/night dial with the moon's phase orbit around it.
///
/// Drawn in the web version's dial units (a 300×300 box centred on Earth) and
/// scaled to fit, so the proportions match the SVG exactly.
struct EarthDialView: View {
    let sunrise: Double
    let sunset: Double
    let moonPhase: Double
    let sky: Sky
    let weatherSymbol: String?
    /// Turns the dial half a day round, so noon and the daylight are at the
    /// top and midnight at the bottom.
    var noonAtTop = false
    /// Stop redrawing the hands when the app is in the background.
    let isPaused: Bool

    var onTapDial: () -> Void
    var onTapWeather: () -> Void

    private let viewSize = Dial.earthViewSize

    /// The hour's place on the dial, in degrees, either way up.
    private func dialAngle(_ hour: Double) -> Double {
        hourToAngle(noonAtTop ? hour + 12 : hour)
    }
    private var center: CGPoint { CGPoint(x: viewSize / 2, y: viewSize / 2) }

    var body: some View {
        GeometryReader { geometry in
            let scale = geometry.size.width / viewSize

            ZStack {
                // The hands sweep continuously, so the dial redraws on its own
                // schedule rather than with the rest of the screen.
                TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: isPaused)) { timeline in
                    Canvas { context, _ in
                        context.scaleBy(x: scale, y: scale)
                        drawMoonOrbit(in: &context)
                        drawDial(in: &context, date: timeline.date)
                    }
                }

                // Native tap targets, positioned over the drawing.
                Color.clear
                    .frame(width: Dial.dayCircleRadius * 2 * scale,
                           height: Dial.dayCircleRadius * 2 * scale)
                    .contentShape(Circle())
                    .onTapGesture(perform: onTapDial)
                    .position(x: center.x * scale, y: center.y * scale)

                if let weatherSymbol {
                    let position = polarToCartesian(
                        center,
                        radius: Dial.dayCircleRadius * 0.5,
                        angle: dialAngle(12)
                    )
                    Image(systemName: weatherSymbol)
                        .font(.system(size: 20 * scale, weight: .light))
                        .foregroundStyle(.black.opacity(0.55))
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                        .onTapGesture(perform: onTapWeather)
                        .position(x: position.x * scale, y: position.y * scale)
                        .accessibilityLabel("Weather forecast")
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement(children: .contain)
    }

    // MARK: - Moon orbit

    private func drawMoonOrbit(in context: inout GraphicsContext) {
        let r = Dial.moonOrbitRadius

        // The moon's path: a faint, plain ring.
        context.stroke(
            Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)),
            with: .color(sky.mutedGrey(nightAlpha: 0.16, dayAlpha: 0.22)),
            lineWidth: 0.6
        )

        // Four small, dim moons on the ring stand for new, first quarter,
        // full and last quarter, in place of words. One steps aside while
        // the real moon is passing over it.
        let moonAngle = -90 + moonPhase * 360
        let unlit = Color(red: 0x1A / 255, green: 0x1A / 255, blue: 0x2E / 255)
        for quarter in 0..<4 {
            let phase = Double(quarter) / 4
            let angle = -90 + phase * 360
            var away = abs((moonAngle - angle).truncatingRemainder(dividingBy: 360))
            if away > 180 { away = 360 - away }
            let shown = min(max((away - 9) / 8, 0), 1)
            guard shown > 0 else { continue }

            let at = polarToCartesian(center, radius: r, angle: angle)
            let size: CGFloat = 4.5
            let disc = Path(ellipseIn: CGRect(x: at.x - size, y: at.y - size, width: size * 2, height: size * 2))
            var mark = context
            mark.opacity = shown
            mark.fill(disc, with: .color(unlit))
            let lit = sky.mutedGrey(nightAlpha: 0.38, dayAlpha: 0.5)
            switch MoonRenderer.litShape(center: at, radius: size, phase: phase) {
            case .none: break
            case .full: mark.fill(disc, with: .color(lit))
            case .partial(let path): mark.fill(path, with: .color(lit))
            }
            mark.stroke(disc, with: .color(sky.mutedGrey(nightAlpha: 0.3, dayAlpha: 0.4)), lineWidth: 0.5)
        }

        drawMoon(in: &context)
    }

    /// The moon sits on its orbit where its phase says it should:
    /// new at the top, first quarter right, full at the bottom, last quarter left.
    private func drawMoon(in context: inout GraphicsContext) {
        let angle = -90 + moonPhase * 360
        let position = polarToCartesian(center, radius: Dial.moonOrbitRadius, angle: angle)
        let r = Dial.moonIconRadius
        let disc = CGRect(x: position.x - r, y: position.y - r, width: r * 2, height: r * 2)

        // Unlit disc.
        context.fill(Path(ellipseIn: disc), with: .color(Color(red: 0x1A / 255, green: 0x1A / 255, blue: 0x2E / 255)))
        context.stroke(
            Path(ellipseIn: disc),
            with: .color(sky.mutedGrey(nightAlpha: 0.4, dayAlpha: 0.5)),
            lineWidth: 0.8
        )

        switch MoonRenderer.litShape(center: position, radius: r, phase: moonPhase) {
        case .none:
            break
        case .full:
            context.drawLayer { layer in
                layer.clip(to: Path(ellipseIn: disc))
                MoonRenderer.drawSurface(in: &layer, center: position, radius: r)
            }
        case .partial(let path):
            context.drawLayer { layer in
                layer.clip(to: path)
                MoonRenderer.drawSurface(in: &layer, center: position, radius: r)
            }
        }
    }

    // MARK: - Day/night dial

    private func drawDial(in context: inout GraphicsContext, date: Date) {
        let r = Dial.dayCircleRadius
        let disc = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
        let discPath = Path(ellipseIn: disc)

        let sunriseAngle = dialAngle(sunrise)
        let sunsetAngle = dialAngle(sunset)

        context.fill(discPath, with: .color(Color(red: 0x0A / 255, green: 0x0E / 255, blue: 0x1A / 255)))

        // Daylight wedge, softened at its edges like the SVG's gaussian blur.
        context.drawLayer { layer in
            layer.clip(to: discPath)
            layer.addFilter(.blur(radius: 4))
            layer.fill(
                wedgePath(center: center, radius: r, startAngle: sunriseAngle, endAngle: sunsetAngle),
                with: .color(Color(red: 0xE8 / 255, green: 0xC8 / 255, blue: 0x4A / 255))
            )
        }

        // Night wedge.
        context.drawLayer { layer in
            layer.clip(to: discPath)
            layer.fill(
                wedgePath(center: center, radius: r, startAngle: sunsetAngle, endAngle: sunriseAngle),
                with: .color(Color(red: 0x0D / 255, green: 0x15 / 255, blue: 0x28 / 255))
            )
        }

        // Stars in the night. They keep their places; the night wedge is a
        // window onto them that widens and narrows with the season.
        context.drawLayer { layer in
            layer.clip(to: discPath)
            layer.clip(to: wedgePath(center: center, radius: r, startAngle: sunsetAngle, endAngle: sunriseAngle))
            for star in Self.dialStars {
                let at = CGPoint(x: center.x + star.x * r, y: center.y + star.y * r)
                if star.glow {
                    let halo = star.size * 3
                    layer.fill(
                        Path(ellipseIn: CGRect(x: at.x - halo, y: at.y - halo, width: halo * 2, height: halo * 2)),
                        with: .color(Color(red: 180 / 255, green: 200 / 255, blue: 1, opacity: star.opacity * 0.15))
                    )
                }
                layer.fill(
                    Path(ellipseIn: CGRect(x: at.x - star.size, y: at.y - star.size, width: star.size * 2, height: star.size * 2)),
                    with: .color(Color(red: 220 / 255, green: 225 / 255, blue: 1, opacity: star.opacity))
                )
            }
        }

        context.stroke(discPath, with: .color(Self.earthBlue), lineWidth: Self.ringWidth)

        drawHands(in: &context, date: date)
        drawStandardTime(in: &context, date: date)
    }

    /// Ordinary clock time, read off the rim: a dot on the ring for the hour
    /// and a smaller one for the minute, with twelve at the top whichever
    /// way up the daylight is. The ring carries no hour marks.
    private func drawStandardTime(in context: inout GraphicsContext, date: Date) {
        let r = Dial.dayCircleRadius
        let parts = Calendar.current.dateComponents([.hour, .minute, .second], from: date)
        let minutes = Double(parts.minute ?? 0) + Double(parts.second ?? 0) / 60
        let hours = Double((parts.hour ?? 0) % 12) + minutes / 60

        // Each dot is ringed in the dial's dark, so the minute still shows
        // when it crosses the hour.
        let dark = Color(red: 0x0D / 255, green: 0x15 / 255, blue: 0x28 / 255)
        func dot(turns: Double, size: CGFloat) {
            let at = polarToCartesian(center, radius: r, angle: turns * 360 - 90)
            let disc = Path(ellipseIn: CGRect(x: at.x - size, y: at.y - size, width: size * 2, height: size * 2))
            context.fill(disc, with: .color(.white))
            context.stroke(disc, with: .color(dark), lineWidth: 0.8)
        }
        dot(turns: hours / 12, size: 3.6)
        dot(turns: minutes / 60, size: 2.2)
    }

    private func drawHands(in context: inout GraphicsContext, date: Date) {
        let calendar = Calendar.current
        let components = calendar.dateComponents([.hour, .minute, .second, .nanosecond], from: date)
        let hour = Double(components.hour ?? 0)
        let minute = Double(components.minute ?? 0)
        let second = Double(components.second ?? 0)
        let fractionalSecond = second + Double(components.nanosecond ?? 0) / 1_000_000_000

        let decimalHours = hour + minute / 60 + fractionalSecond / 3600
        let handAngle = dialAngle(decimalHours)

        // Sweeping second hand.
        let secondAngle = (fractionalSecond / 60) * 360 - 90
        var secondHand = Path()
        secondHand.move(to: polarToCartesian(center, radius: -12, angle: secondAngle))
        secondHand.addLine(to: polarToCartesian(center, radius: Dial.dayCircleRadius - 10, angle: secondAngle))
        context.stroke(
            secondHand,
            with: .color(.white.opacity(0.12)),
            style: StrokeStyle(lineWidth: 0.75, lineCap: .round)
        )

        // 24-hour hand: a narrow kite through the centre.
        let tip = polarToCartesian(center, radius: Dial.dayCircleRadius - 8, angle: handAngle)
        let tail = polarToCartesian(center, radius: -18, angle: handAngle)
        let left = polarToCartesian(center, radius: 4, angle: handAngle + 90)
        let right = polarToCartesian(center, radius: 4, angle: handAngle - 90)

        var hand = Path()
        hand.move(to: tip)
        hand.addLine(to: left)
        hand.addLine(to: tail)
        hand.addLine(to: right)
        hand.closeSubpath()
        context.fill(hand, with: .color(Color(red: 1, green: 140 / 255, blue: 100 / 255, opacity: 0.85)))

        // Hub.
        context.fill(
            Path(ellipseIn: CGRect(x: center.x - 6, y: center.y - 6, width: 12, height: 12)),
            with: .color(Self.earthBlue)
        )
        context.fill(
            Path(ellipseIn: CGRect(x: center.x - 3, y: center.y - 3, width: 6, height: 6)),
            with: .color(Color(red: 0x0D / 255, green: 0x15 / 255, blue: 0x28 / 255))
        )
    }

    private struct DialStar {
        var x: Double, y: Double, size: Double, opacity: Double
        var glow: Bool
    }

    /// Scattered over the whole disc, in units of its radius, the same on
    /// every launch.
    private static let dialStars: [DialStar] = {
        var rng = Mulberry32(seed: 7)
        var stars: [DialStar] = []
        while stars.count < 90 {
            let x = rng.next() * 2 - 1, y = rng.next() * 2 - 1
            let roll = rng.next(), size = rng.next(), opacity = rng.next()
            guard x * x + y * y < 0.94 else { continue }
            if roll < 0.07 {
                stars.append(DialStar(x: x, y: y, size: 0.8 + size * 0.5, opacity: 0.75 + opacity * 0.25, glow: true))
            } else if roll < 0.30 {
                stars.append(DialStar(x: x, y: y, size: 0.5 + size * 0.3, opacity: 0.4 + opacity * 0.3, glow: false))
            } else {
                stars.append(DialStar(x: x, y: y, size: 0.25 + size * 0.3, opacity: 0.18 + opacity * 0.3, glow: false))
            }
        }
        return stars
    }()

    /// The blue rim of the day circle.
    private static let ringWidth: CGFloat = 3.0

    static let earthBlue = Color(red: 0x4A / 255, green: 0x9E / 255, blue: 1)
}
