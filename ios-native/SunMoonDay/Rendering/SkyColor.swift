import SwiftUI

struct Sky {
    var color: Color
    /// 0 = full daylight, 1 = full night.
    var starOpacity: Double

    /// How "daytime" the sky reads, 0–1. Drives the colour of labels and
    /// outlines so they stay legible against a bright background.
    var dayBlend: Double { 1 - starOpacity }
}

enum SkyPalette {
    private typealias RGB = (r: Double, g: Double, b: Double)

    private static let black: RGB = (0, 0, 0)
    private static let deepNavy: RGB = (8, 12, 30)
    private static let twilight: RGB = (25, 40, 80)
    private static let dawnBlue: RGB = (90, 130, 180)
    private static let daylight: RGB = (240, 242, 245)
    private static let white: RGB = (255, 255, 255)

    static let staticDarkBlue = Sky(color: Color(red: 22 / 255, green: 22 / 255, blue: 52 / 255), starOpacity: 1)
    static let staticBlack = Sky(color: .black, starOpacity: 1)

    static func sky(for mode: BackgroundMode, hour: Double, sunrise: Double, sunset: Double) -> Sky {
        switch mode {
        case .darkBlue: return staticDarkBlue
        case .black: return staticBlack
        case .daylight: return dynamicSky(hour: hour, sunrise: sunrise, sunset: sunset)
        }
    }

    /// A continuous day/night gradient keyed to the local sunrise and sunset.
    static func dynamicSky(hour: Double, sunrise: Double, sunset: Double) -> Sky {
        let preDawn = sunrise - 1.5     // first hint of light
        let dawn = sunrise - 0.5        // twilight brightening
        let dayStart = sunrise + 0.75   // initial daylight
        let dayFull = sunrise + 2.75    // full white
        let dayEndFull = sunset - 2.75  // start fading from white
        let dayEnd = sunset - 0.75      // start of evening
        let dusk = sunset + 0.5         // twilight darkening
        let postDusk = sunset + 1.5     // full night

        let rgb: RGB
        let starOpacity: Double

        switch hour {
        case ..<preDawn:
            rgb = black
            starOpacity = 1

        case ..<dawn:
            let t = (hour - preDawn) / (dawn - preDawn)
            rgb = mix(black, deepNavy, t)
            starOpacity = lerp(1, 0.6, t)

        case ..<sunrise:
            let t = (hour - dawn) / (sunrise - dawn)
            rgb = mix(deepNavy, twilight, t)
            starOpacity = lerp(0.6, 0.2, t)

        case ..<dayStart:
            let t = (hour - sunrise) / (dayStart - sunrise)
            rgb = t < 0.5
                ? mix(twilight, dawnBlue, t * 2)
                : mix(dawnBlue, daylight, (t - 0.5) * 2)
            starOpacity = lerp(0.2, 0, t)

        case ..<dayFull:
            let t = (hour - dayStart) / (dayFull - dayStart)
            rgb = mix(daylight, white, t)
            starOpacity = 0

        case ..<dayEndFull:
            rgb = white
            starOpacity = 0

        case ..<dayEnd:
            let t = (hour - dayEndFull) / (dayEnd - dayEndFull)
            rgb = mix(white, daylight, t)
            starOpacity = 0

        case ..<sunset:
            let t = (hour - dayEnd) / (sunset - dayEnd)
            rgb = mix(daylight, dawnBlue, t)
            starOpacity = 0

        case ..<dusk:
            let t = (hour - sunset) / (dusk - sunset)
            rgb = t < 0.5
                ? mix(dawnBlue, twilight, t * 2)
                : mix(twilight, deepNavy, (t - 0.5) * 2)
            starOpacity = lerp(0, 0.6, t)

        case ..<postDusk:
            let t = (hour - dusk) / (postDusk - dusk)
            rgb = mix(deepNavy, black, t)
            starOpacity = lerp(0.6, 1, t)

        default:
            rgb = black
            starOpacity = 1
        }

        return Sky(
            color: Color(red: rgb.r / 255, green: rgb.g / 255, blue: rgb.b / 255),
            starOpacity: starOpacity
        )
    }

    private static func mix(_ a: RGB, _ b: RGB, _ t: Double) -> RGB {
        (lerp(a.r, b.r, t), lerp(a.g, b.g, t), lerp(a.b, b.b, t))
    }
}

extension Sky {
    /// Grey that fades from near-white at night to mid-grey in daylight,
    /// used for orbit strokes and dial labels.
    func mutedGrey(nightAlpha: Double, dayAlpha: Double) -> Color {
        let channel = lerp(255, 120, dayBlend) / 255
        return Color(
            red: channel,
            green: channel,
            blue: channel,
            opacity: lerp(nightAlpha, dayAlpha, dayBlend)
        )
    }

    var isBright: Bool { dayBlend > 0.5 }

    /// Foreground for chrome drawn directly on the background (date, info button).
    var chromeColor: Color {
        isBright ? Color.black.opacity(0.25) : Color.white.opacity(0.45)
    }

    var chromeBorderColor: Color {
        isBright ? Color.black.opacity(0.15) : Color.white.opacity(0.35)
    }

    var dateColor: Color {
        isBright ? Color.black.opacity(0.18) : Color.white.opacity(0.35)
    }

    var seasonLabelColor: Color {
        isBright ? Color(white: 0.6) : Color(red: 0.4, green: 0.4, blue: 0.47)
    }

    var seasonDateColor: Color {
        isBright ? Color(white: 0.53) : Color(red: 0.27, green: 0.27, blue: 0.33)
    }

    var orbitRingColor: Color {
        isBright ? Color(white: 0.53) : Color(red: 0.33, green: 0.33, blue: 0.4)
    }
}
