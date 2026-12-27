import Foundation
import SwiftUI

/// Deterministic 32-bit PRNG (mulberry32), so the star field is identical on
/// every launch.
struct Mulberry32 {
    private var state: UInt32

    init(seed: UInt32) { state = seed }

    mutating func next() -> Double {
        state = state &+ 0x6D2B_79F5
        var t = state
        t = (t ^ (t >> 15)) &* (t | 1)
        t ^= t &+ ((t ^ (t >> 7)) &* (t | 61))
        return Double(t ^ (t >> 14)) / 4_294_967_296
    }
}

struct Star {
    var position: CGPoint
    var radius: CGFloat
    var opacity: Double
    /// Bright stars get a soft halo.
    var hasGlow: Bool
}

enum StarField {
    /// Stars are laid out in the 800×800 dial coordinate space.
    static let stars: [Star] = generate(count: 200, size: Dial.svgSize)

    private static func generate(count: Int, size: CGFloat) -> [Star] {
        var rng = Mulberry32(seed: 42)
        var stars: [Star] = []
        stars.reserveCapacity(count)

        for _ in 0..<count {
            let roll = rng.next()
            let isBright = roll < 0.08
            let isMedium = roll >= 0.08 && roll < 0.25

            let x = CGFloat(rng.next()) * size
            let y = CGFloat(rng.next()) * size

            let radius: CGFloat
            let opacity: Double
            if isBright {
                radius = CGFloat(rng.next()) * 1.5 + 1.5
                opacity = rng.next() * 0.3 + 0.7
            } else if isMedium {
                radius = CGFloat(rng.next()) * 0.8 + 0.8
                opacity = rng.next() * 0.3 + 0.3
            } else {
                radius = CGFloat(rng.next()) * 0.6 + 0.2
                opacity = rng.next() * 0.3 + 0.05
            }

            stars.append(Star(position: CGPoint(x: x, y: y), radius: radius, opacity: opacity, hasGlow: isBright))
        }
        return stars
    }

    static func draw(in context: inout GraphicsContext, starOpacity: Double) {
        guard starOpacity > 0.001 else { return }

        for star in stars {
            if star.hasGlow {
                let glowRadius = star.radius * 3
                context.fill(
                    Path(ellipseIn: CGRect(
                        x: star.position.x - glowRadius,
                        y: star.position.y - glowRadius,
                        width: glowRadius * 2,
                        height: glowRadius * 2
                    )),
                    with: .color(Color(red: 180 / 255, green: 200 / 255, blue: 1,
                                       opacity: star.opacity * starOpacity * 0.15))
                )
            }
            context.fill(
                Path(ellipseIn: CGRect(
                    x: star.position.x - star.radius,
                    y: star.position.y - star.radius,
                    width: star.radius * 2,
                    height: star.radius * 2
                )),
                with: .color(Color(red: 220 / 255, green: 225 / 255, blue: 1,
                                   opacity: star.opacity * starOpacity))
            )
        }
    }
}
