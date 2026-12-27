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
    /// Stop redrawing the hands when the app is in the background.
    let isPaused: Bool

    var onTapDial: () -> Void
    var onTapWeather: () -> Void

    private let viewSize = Dial.earthViewSize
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
                        angle: hourToAngle(12)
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

        context.stroke(
            Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)),
            with: .color(sky.mutedGrey(nightAlpha: 0.3, dayAlpha: 0.4)),
            style: StrokeStyle(lineWidth: 1, dash: [1.5, 8])
        )

        let labelColor = sky.mutedGrey(nightAlpha: 0.3, dayAlpha: 0.4)
        func label(_ string: String, x: CGFloat, y: CGFloat, alignment: HorizontalAlignment) {
            context.drawBaselineText(
                string,
                at: CGPoint(x: x, y: y),
                size: 11,
                color: labelColor,
                alignment: alignment
            )
        }

        label("New", x: center.x, y: center.y - r - 10, alignment: .center)
        label("Full", x: center.x, y: center.y + r + 18, alignment: .center)
        label("First", x: center.x + r - 6, y: center.y + 4, alignment: .leading)
        label("Quarter", x: center.x + r - 6, y: center.y + 16, alignment: .leading)
        label("Last", x: center.x - r + 6, y: center.y + 4, alignment: .trailing)
        label("Quarter", x: center.x - r + 6, y: center.y + 16, alignment: .trailing)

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

        let sunriseAngle = hourToAngle(sunrise)
        let sunsetAngle = hourToAngle(sunset)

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

        context.stroke(discPath, with: .color(Self.earthBlue), lineWidth: 1.5)

        drawHands(in: &context, date: date)
    }

    private func drawHands(in context: inout GraphicsContext, date: Date) {
        let calendar = Calendar.current
        let components = calendar.dateComponents([.hour, .minute, .second, .nanosecond], from: date)
        let hour = Double(components.hour ?? 0)
        let minute = Double(components.minute ?? 0)
        let second = Double(components.second ?? 0)
        let fractionalSecond = second + Double(components.nanosecond ?? 0) / 1_000_000_000

        let decimalHours = hour + minute / 60 + fractionalSecond / 3600
        let handAngle = hourToAngle(decimalHours)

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

    static let earthBlue = Color(red: 0x4A / 255, green: 0x9E / 255, blue: 1)
}
