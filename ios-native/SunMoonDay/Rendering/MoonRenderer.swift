import SwiftUI

enum MoonRenderer {

    /// What to draw for the lit portion of the moon at a given phase.
    enum LitShape {
        case none           // new moon
        case full           // full moon
        case partial(Path)  // crescent or gibbous
    }

    /// The illuminated portion of the disc.
    ///
    /// The terminator is half of an ellipse whose x semi-axis shrinks to zero
    /// at the quarters and whose bulge flips side between crescent and gibbous.
    static func litShape(center: CGPoint, radius r: CGFloat, phase rawPhase: Double) -> LitShape {
        let phase = rawPhase.truncatingRemainder(dividingBy: 1) < 0
            ? rawPhase.truncatingRemainder(dividingBy: 1) + 1
            : rawPhase.truncatingRemainder(dividingBy: 1)

        if phase < 0.01 || phase > 0.99 { return .none }
        if abs(phase - 0.5) < 0.01 { return .full }

        let k = cos(phase * 2 * .pi)
        let isWaxing = phase < 0.5

        // Signed x semi-axis of the terminator: its sign is the bulge direction.
        let terminatorAxis = CGFloat(isWaxing ? k : -k) * r

        let steps = 48
        var path = Path()

        // Lit limb: the right half of the disc when waxing, the left when waning.
        for step in 0...steps {
            let t = Double(step) / Double(steps)
            let angle = isWaxing
                ? (-90 + t * 180) * .pi / 180   // top → right → bottom
                : (-90 - t * 180) * .pi / 180   // top → left → bottom
            let point = CGPoint(
                x: center.x + r * CGFloat(cos(angle)),
                y: center.y + r * CGFloat(sin(angle))
            )
            if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }

        // Terminator: back from the bottom of the disc to the top.
        for step in 0...steps {
            let t = Double(step) / Double(steps)
            let angle = (90 - t * 180) * .pi / 180
            path.addLine(to: CGPoint(
                x: center.x + terminatorAxis * CGFloat(cos(angle)),
                y: center.y + r * CGFloat(sin(angle))
            ))
        }

        path.closeSubpath()
        return .partial(path)
    }

    /// The moon's textured surface: a warm radial gradient with craters and maria.
    static func drawSurface(in context: inout GraphicsContext, center: CGPoint, radius r: CGFloat) {
        let disc = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)

        context.fill(
            Path(ellipseIn: disc),
            with: .radialGradient(
                Gradient(stops: [
                    .init(color: Color(red: 0xE8 / 255, green: 0xE4 / 255, blue: 0xD4 / 255), location: 0),
                    .init(color: Color(red: 0xC8 / 255, green: 0xC0 / 255, blue: 0xA8 / 255), location: 0.6),
                    .init(color: Color(red: 0xA8 / 255, green: 0x9E / 255, blue: 0x88 / 255), location: 1),
                ]),
                center: CGPoint(x: center.x - 0.2 * r, y: center.y - 0.24 * r),
                startRadius: 0,
                endRadius: r
            )
        )

        // Craters, as offsets in the web version's 14pt moon.
        let unit = r / 14
        let craters: [(dx: CGFloat, dy: CGFloat, radius: CGFloat, grey: Double, opacity: Double)] = [
            (-4, -3, 3.5, 0xB8, 0.5),
            (5, 2, 2.5, 0xB0, 0.45),
            (-1, 5, 2.0, 0xB8, 0.4),
            (2, -5, 1.5, 0xC0, 0.35),
            (-5, 2, 1.8, 0xA8, 0.4),
        ]
        for crater in craters {
            let cr = crater.radius * unit
            context.fill(
                Path(ellipseIn: CGRect(
                    x: center.x + crater.dx * unit - cr,
                    y: center.y + crater.dy * unit - cr,
                    width: cr * 2,
                    height: cr * 2
                )),
                with: .color(Color(
                    red: crater.grey / 255,
                    green: (crater.grey - 8) / 255,
                    blue: (crater.grey - 32) / 255,
                    opacity: crater.opacity
                ))
            )
        }

        // Maria: dark patches, rotated slightly.
        let mariaColor = Color(red: 0x9A / 255, green: 0x94 / 255, blue: 0x80 / 255)
        drawRotatedEllipse(
            in: &context,
            center: CGPoint(x: center.x - 2 * unit, y: center.y - 1 * unit),
            rx: 5 * unit, ry: 3.5 * unit, degrees: -20,
            color: mariaColor.opacity(0.3)
        )
        drawRotatedEllipse(
            in: &context,
            center: CGPoint(x: center.x + 3 * unit, y: center.y + 4 * unit),
            rx: 3 * unit, ry: 2 * unit, degrees: 15,
            color: mariaColor.opacity(0.25)
        )
    }

    private static func drawRotatedEllipse(
        in context: inout GraphicsContext,
        center: CGPoint,
        rx: CGFloat,
        ry: CGFloat,
        degrees: Double,
        color: Color
    ) {
        let ellipse = Path(ellipseIn: CGRect(x: -rx, y: -ry, width: rx * 2, height: ry * 2))
        let transform = CGAffineTransform(translationX: center.x, y: center.y)
            .rotated(by: degrees * .pi / 180)
        context.fill(ellipse.applying(transform), with: .color(color))
    }
}
