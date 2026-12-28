import SwiftUI

/// The year as a strip below the dial: the hours of daylight on each day
/// form a ribbon of sky through the black of night, swelling towards summer
/// and pinching in winter. A small sun stands on today, which is why the
/// wedge of sky on the dial above is as wide as it is.
struct YearBand: View {
    var latitude: Double
    /// 1 on the first of January.
    var dayOfYear: Int

    private static let night = Color.black
    private static let sky = Color(red: 0.42, green: 0.68, blue: 0.94)
    private static let silver = Color(red: 0.87, green: 0.89, blue: 0.91)
    private static let sun = Color(red: 1.0, green: 0.93, blue: 0.62)
    private static let line = Color.white.opacity(0.32)

    private func dayLength(_ day: Int) -> Double {
        let wrapped = ((day - 1) % 365 + 365) % 365 + 1
        return min(24, max(0, Astronomy.sunTimes(dayOfYear: wrapped, latitude: latitude).dayLength))
    }

    var body: some View {
        Canvas { context, size in
            // A row below for the months.
            let band = CGRect(x: 0, y: 0, width: size.width, height: size.height * 0.88)
            let mid = band.midY
            // A little more than the year is shown, so today's sun has room
            // even on the first or last day.
            let spare = 14.0
            let perDay = band.width / (365 + spare * 2)
            func x(_ day: Double) -> Double { (day - 0.5 + spare) * perDay }
            func half(_ day: Int) -> Double { dayLength(day) / 24 * band.height / 2 }

            let frame = Path(roundedRect: band, cornerRadius: band.height * 0.16)
            context.fill(frame, with: .color(Self.night))

            context.drawLayer { layer in
                layer.clip(to: frame)

                // Stars in the night, above and below the ribbon.
                var seed: UInt64 = 11
                func chance() -> Double {
                    seed = seed &* 6364136223846793005 &+ 1442695040888963407
                    return Double(seed >> 33) / Double(1 << 31)
                }
                var stars = Path()
                for _ in 0..<70 {
                    let at = CGPoint(x: chance() * band.width, y: band.minY + chance() * band.height)
                    let r = 0.4 + chance() * 0.7
                    stars.addEllipse(in: CGRect(x: at.x - r, y: at.y - r, width: r * 2, height: r * 2))
                }
                layer.fill(stars, with: .color(Self.silver.opacity(0.55)))

                // The ribbon of daylight, with midday along its middle.
                var ribbon = Path()
                let first = Int(-spare), last = Int(365 + spare) + 1
                ribbon.move(to: CGPoint(x: x(Double(first)), y: mid - half(first)))
                for day in stride(from: first, through: last, by: 2) {
                    ribbon.addLine(to: CGPoint(x: x(Double(day)), y: mid - half(day)))
                }
                for day in stride(from: last, through: first, by: -2) {
                    ribbon.addLine(to: CGPoint(x: x(Double(day)), y: mid + half(day)))
                }
                ribbon.closeSubpath()
                layer.drawLayer { soft in
                    soft.addFilter(.blur(radius: band.height * 0.02))
                    soft.fill(ribbon, with: .color(Self.sky))
                }

                // Today.
                let today = x(Double(dayOfYear))
                var hair = Path()
                hair.move(to: CGPoint(x: today, y: band.minY))
                hair.addLine(to: CGPoint(x: today, y: band.maxY))
                layer.stroke(hair, with: .color(.white.opacity(0.45)), lineWidth: 1)
                WoodcutSun.draw(in: &layer, at: CGPoint(x: today, y: mid), disc: band.height * 0.085, colour: Self.sun)
            }
            context.stroke(frame, with: .color(Self.line), lineWidth: 1.5)

            // The months, as ticks along the foot.
            var ticks = Path()
            var start = 1
            for length in [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31, 0] {
                ticks.move(to: CGPoint(x: x(Double(start) - 0.5), y: band.maxY + size.height * 0.03))
                ticks.addLine(to: CGPoint(x: x(Double(start) - 0.5), y: band.maxY + size.height * 0.09))
                start += length
            }
            context.stroke(ticks, with: .color(Self.line), style: StrokeStyle(lineWidth: 1, lineCap: .round))
        }
        .accessibilityElement()
        .accessibilityLabel("Daylight through the year")
        .accessibilityValue(spoken)
    }

    private var spoken: String {
        let minutes = Int((dayLength(dayOfYear) * 60).rounded())
        return "Today, \(minutes / 60) hours \(minutes % 60) minutes of daylight"
    }
}
