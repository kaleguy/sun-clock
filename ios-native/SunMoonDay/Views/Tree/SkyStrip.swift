import SwiftUI

/// Today laid out flat, midnight to midnight, with the horizon as a line:
/// the moon, in its phase, and the sun each ride an arch that rises out of
/// the earth, crosses the sky and sinks again. The sky behind them is dark
/// or light by the hour, so it shows at a glance whether the moon is up,
/// and whether it is up in daylight or in the dark.
struct SkyStrip: View {
    /// Decimal hours, 0 to 24.
    var hour: Double
    var sunTimes: Astronomy.SunTimes
    var moonTimes: Astronomy.MoonTimes
    /// 0 new, 0.5 full.
    var moonPhase: Double

    private static let skyDim = Color(red: 0.12, green: 0.22, blue: 0.46)
    private static let skyBright = Color(red: 0.42, green: 0.68, blue: 0.94)
    private static let silver = Color(red: 0.87, green: 0.89, blue: 0.91)
    private static let sunLow = Color(red: 1.0, green: 0.62, blue: 0.30)
    private static let sunHigh = Color(red: 1.0, green: 0.93, blue: 0.62)
    private static let line = Color.white.opacity(0.32)

    /// A body's daily round: when it stands highest, how long it is up for
    /// on either side of that, and how long it takes to come round again.
    private struct Round {
        var transit: Double, half: Double, period: Double

        /// Height from -1, deepest under the earth, through 0 at the
        /// horizon to 1 at its highest.
        func height(at hour: Double) -> Double {
            var d = hour - transit
            while d > period / 2 { d -= period }
            while d < -period / 2 { d += period }
            let edge = cos(2 * .pi * half / period)
            let a = cos(2 * .pi * d / period) - edge
            return a >= 0 ? a / max(0.0001, 1 - edge) : a / max(0.0001, 1 + edge)
        }
    }

    private var sun: Round {
        Round(transit: (sunTimes.sunrise + sunTimes.sunset) / 2, half: min(11.99, max(0.01, sunTimes.dayLength / 2)), period: 24)
    }

    /// Nil when the moon does not rise today.
    private var moon: Round? {
        guard let rise = moonTimes.moonrise else { return nil }
        // Up all day, near the poles.
        guard var set = moonTimes.moonset else { return Round(transit: 12, half: 12.3, period: 24.84) }
        if set < rise { set += 24 }
        return Round(transit: (rise + set) / 2, half: (set - rise) / 2, period: 24.84)
    }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let band = CGRect(x: 0, y: 0, width: size.width, height: size.height * 0.88)
            let horizon = band.minY + band.height * 0.64
            let rise = band.height * 0.50, sink = band.height * 0.24
            let now = hour.truncatingRemainder(dividingBy: 24)
            let x = { (h: Double) in band.minX + h / 24 * band.width }
            let y = { (height: Double) in horizon - (height >= 0 ? height * rise : height * sink) }
            let moonHeight = moon?.height(at: now)

            ZStack {
                Canvas { context, _ in
                    let frame = Path(roundedRect: band, cornerRadius: band.height * 0.16)
                    context.drawLayer { layer in
                        layer.clip(to: frame)

                        // The sky, dark or light by the hour.
                        let stops = (0...48).map { i -> Gradient.Stop in
                            let light = SkyLight.share(hour: Double(i) / 2, sunrise: sunTimes.sunrise, sunset: sunTimes.sunset)
                            return .init(color: Self.skyDim.mixed(with: Self.skyBright, light), location: Double(i) / 48)
                        }
                        layer.fill(Path(band), with: .linearGradient(
                            Gradient(stops: stops),
                            startPoint: CGPoint(x: band.minX, y: 0), endPoint: CGPoint(x: band.maxX, y: 0)
                        ))

                        // The earth.
                        layer.fill(Path(CGRect(x: band.minX, y: horizon, width: band.width, height: band.maxY - horizon)), with: .color(.black))

                        func path(_ round: Round) -> Path {
                            var path = Path()
                            for step in 0...96 {
                                let h = Double(step) / 4
                                let point = CGPoint(x: x(h), y: y(round.height(at: h)))
                                if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
                            }
                            return path
                        }
                        let dashed = StrokeStyle(lineWidth: 1, lineCap: .round, dash: [1, 4])
                        layer.stroke(path(sun), with: .color(Self.sunHigh.opacity(0.45)), style: dashed)
                        if let moon {
                            layer.stroke(path(moon), with: .color(Self.silver.opacity(0.75)), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
                        }

                        var ground = Path()
                        ground.move(to: CGPoint(x: band.minX, y: horizon))
                        ground.addLine(to: CGPoint(x: band.maxX, y: horizon))
                        layer.stroke(ground, with: .color(Self.line), lineWidth: 1.5)

                        // Now.
                        var hair = Path()
                        hair.move(to: CGPoint(x: x(now), y: band.minY))
                        hair.addLine(to: CGPoint(x: x(now), y: band.maxY))
                        layer.stroke(hair, with: .color(.white.opacity(0.45)), lineWidth: 1)

                        // The sun on its arch; under the earth, the ember.
                        let sunHeight = sun.height(at: now)
                        let at = CGPoint(x: x(now), y: y(sunHeight))
                        if sunHeight >= 0 {
                            WoodcutSun.draw(in: &layer, at: at, disc: band.height * 0.055, colour: Self.sunLow.mixed(with: Self.sunHigh, min(1, sunHeight * 2.5)))
                        } else {
                            let r = band.height * 0.03
                            layer.fill(Path(ellipseIn: CGRect(x: at.x - r, y: at.y - r, width: r * 2, height: r * 2)), with: .color(Self.sunLow))
                        }
                    }
                    context.stroke(frame, with: .color(Self.line), lineWidth: 1.5)

                    // Every third hour, as ticks along the foot; the
                    // quarters of the day stand a little taller.
                    var ticks = Path()
                    for h in stride(from: 0, through: 24, by: 3) {
                        let tall = h % 6 == 0
                        ticks.move(to: CGPoint(x: x(Double(h)), y: band.maxY + size.height * 0.03))
                        ticks.addLine(to: CGPoint(x: x(Double(h)), y: band.maxY + size.height * (tall ? 0.10 : 0.07)))
                    }
                    context.stroke(ticks, with: .color(Self.line), style: StrokeStyle(lineWidth: 1, lineCap: .round))
                }

                if let moonHeight {
                    let side = band.height * 0.27
                    MoonBadge(phase: moonPhase)
                        .frame(width: side, height: side)
                        // Dim while it is under the earth.
                        .opacity(moonHeight >= 0 ? 1 : 0.4)
                        .position(x: min(max(x(now), side * 0.6), band.maxX - side * 0.6), y: y(moonHeight))
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel("The moon today")
        .accessibilityValue(spoken)
    }

    private var spoken: String {
        let name = Astronomy.moonPhaseName(moonPhase).name
        guard let moon else { return "\(name), does not rise today" }
        return "\(name), \(moon.height(at: hour.truncatingRemainder(dividingBy: 24)) >= 0 ? "above" : "below") the horizon"
    }
}
