import Foundation
import SwiftUI

/// Layout constants, in the same units as the web version's 800×800 SVG
/// viewBox, so the two renderers stay visually identical.
enum Dial {
    static let svgSize: CGFloat = 800
    static let center: CGFloat = svgSize / 2
    static let orbitRadius: CGFloat = 210
    static let dayCircleRadius: CGFloat = 85
    static let sunRadius: CGFloat = 34
    static let moonOrbitRadius: CGFloat = 112
    static let moonIconRadius: CGFloat = 14

    /// Side length of the earth-and-moon view, cropped tight around the
    /// moon's orbit so the dial can run from edge to edge of the screen.
    static let earthViewSize: CGFloat = (moonOrbitRadius + moonIconRadius + 4) * 2

    /// Side length of the orbit view, cropped tight around the orbit circle.
    static let orbitViewSize: CGFloat = (orbitRadius + 115) * 2
}

/// Maps an hour of the day to an angle on the 24-hour dial, in degrees.
/// 6am sits at the 3 o'clock position so that midnight is at the top.
func hourToAngle(_ hour: Double) -> Double {
    ((hour - 6) / 24) * 360
}

func polarToCartesian(_ center: CGPoint, radius: CGFloat, angle degrees: Double) -> CGPoint {
    let radians = degrees * .pi / 180
    return CGPoint(
        x: center.x + radius * CGFloat(cos(radians)),
        y: center.y + radius * CGFloat(sin(radians))
    )
}

/// A pie wedge from `startAngle` to `endAngle`, sweeping in the direction of
/// increasing angle (clockwise on screen).
func wedgePath(center: CGPoint, radius: CGFloat, startAngle: Double, endAngle: Double) -> Path {
    var sweep = endAngle - startAngle
    if sweep < 0 { sweep += 360 }

    var path = Path()
    path.move(to: center)
    path.addLine(to: polarToCartesian(center, radius: radius, angle: startAngle))
    path.addArc(
        center: center,
        radius: radius,
        startAngle: .degrees(startAngle),
        endAngle: .degrees(startAngle + sweep),
        clockwise: false
    )
    path.closeSubpath()
    return path
}

func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double {
    a + (b - a) * t
}

extension GraphicsContext {
    /// Draws text the way SVG does: the given point is on the text's baseline,
    /// not at the centre of its box. Lets the layout constants carry over
    /// unchanged from the web version.
    mutating func drawBaselineText(
        _ string: String,
        at point: CGPoint,
        size: CGFloat,
        weight: Font.Weight = .light,
        color: Color,
        alignment: HorizontalAlignment = .center
    ) {
        // The system font sits roughly 21% of its size below the baseline.
        let descender = size * 0.21
        let anchor: UnitPoint
        switch alignment {
        case .leading: anchor = .bottomLeading
        case .trailing: anchor = .bottomTrailing
        default: anchor = .bottom
        }

        draw(
            Text(string)
                .font(.system(size: size, weight: weight))
                .foregroundColor(color),
            at: CGPoint(x: point.x, y: point.y + descender),
            anchor: anchor
        )
    }
}
