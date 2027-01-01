import SwiftUI

enum BackgroundMode: String, CaseIterable, Identifiable {
    case darkBlue
    case black
    case daylight

    var id: String { rawValue }

    var title: String {
        switch self {
        case .darkBlue: return "Dark Blue"
        case .black: return "Black"
        case .daylight: return "Daylight"
        }
    }

    var next: BackgroundMode {
        let all = BackgroundMode.allCases
        let index = all.firstIndex(of: self) ?? 0
        return all[(index + 1) % all.count]
    }
}

/// The app's top-level screens, in the order they are swiped through.
enum AppPage: String, CaseIterable, Identifiable {
    case clock
    case tree
    case globe

    var id: String { rawValue }
}

/// Keys match the web version's `localStorage` keys so the names stay
/// recognisable across platforms.
enum SettingsKey {
    static let backgroundMode = "sunClock_bgMode"
    static let showWeather = "sunClock_showWeather"
    static let cityIndex = "sunClock_cityIndex"
    static let page = "sunClock_page"
    /// The day dial's orientation: daylight at the top instead of the bottom.
    static let noonAtTop = "sunClock_noonAtTop"
    /// Whether the moon is out on the globe screen.
    static let globeMoon = "sunClock_globeMoon"
    static let globeClouds = "sunClock_globeClouds"
    static let globeSpin = "sunClock_globeSpin"
    static let globeEquator = "sunClock_globeEquator"
    /// Keep the display lit while the device is on power.
    static let keepAwake = "sunClock_keepAwake"
}
