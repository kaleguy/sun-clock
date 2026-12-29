import Foundation

/// Solar and lunar calculations.
///
/// Ported from the web version's `SunClock.tsx` so the dial renders identically.
/// These are low-precision approximations (good to a few minutes) chosen for
/// smooth real-time animation rather than ephemeris accuracy.
enum Astronomy {

    static let synodicPeriod = 29.53058770576

    /// Winter solstice is ~Dec 21 = day 355 of the year.
    static let winterSolsticeDay = 355.0

    private static var calendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        return cal
    }()

    // MARK: - Calendar helpers

    static func dayOfYear(_ date: Date) -> Int {
        calendar.ordinality(of: .day, in: .year, for: date) ?? 1
    }

    static func daysInYear(_ date: Date) -> Int {
        calendar.range(of: .day, in: .year, for: date)?.count ?? 365
    }

    /// Earth's angular position on its orbit, in degrees.
    /// 90° (bottom of the dial) is the winter solstice; the angle advances
    /// clockwise through the year.
    static func orbitAngle(_ date: Date) -> Double {
        let day = Double(dayOfYear(date))
        let total = Double(daysInYear(date))
        let daysSinceSolstice = (day - winterSolsticeDay + total)
            .truncatingRemainder(dividingBy: total)
        return 90 + (daysSinceSolstice / total) * 360
    }

    // MARK: - Sun

    struct SunTimes {
        /// Hours after midnight, 0..<24.
        var sunrise: Double
        var sunset: Double

        var dayLength: Double { sunset - sunrise }
    }

    static func sunTimes(dayOfYear: Int, latitude: Double) -> SunTimes {
        let declination = 23.45 * sin((360.0 / 365.0) * (Double(dayOfYear) - 81) * .pi / 180)
        let latRad = latitude * .pi / 180
        let declRad = declination * .pi / 180
        let cosOmega = -tan(latRad) * tan(declRad)

        // Polar day / polar night.
        if cosOmega < -1 { return SunTimes(sunrise: 0, sunset: 24) }
        if cosOmega > 1 { return SunTimes(sunrise: 12, sunset: 12) }

        let omega = acos(cosOmega) * 180 / .pi
        return SunTimes(sunrise: 12 - omega / 15, sunset: 12 + omega / 15)
    }

    /// How many hours after 12:00 on the clock the sun is highest.
    ///
    /// `sunTimes` is in solar time, centred on 12:00. The clock differs from
    /// it by daylight saving, by where the place sits in its time zone, and by
    /// the equation of time: in New York in June the sun peaks near 1 PM.
    /// Returns 0 when the place is clearly not in the clock's time zone.
    static func solarNoonShift(date: Date, longitude: Double, timeZone: TimeZone = .current) -> Double {
        let b = 2 * Double.pi * (Double(dayOfYear(date)) - 81) / 364
        let equationOfTime = 9.87 * sin(2 * b) - 7.53 * cos(b) - 1.5 * sin(b)
        let zone = Double(timeZone.secondsFromGMT(for: date)) / 3600
        let shift = zone - longitude / 15 - equationOfTime / 60
        return abs(shift) <= 3 ? shift : 0
    }

    // MARK: - Moon

    struct MoonTimes {
        var moonrise: Double?
        var moonset: Double?
        var moonriseDirection: String
        var moonsetDirection: String
    }

    /// Approximate moonrise/moonset times and azimuth directions.
    ///
    /// Uses the moon's ecliptic longitude to estimate declination, then computes
    /// rise/set like the sun but with a parallax-adjusted horizon altitude.
    static func moonTimes(date: Date, latitude: Double, longitude: Double) -> MoonTimes {
        let toRad = Double.pi / 180
        let toDeg = 180 / Double.pi

        // Julian date.
        let jd = date.timeIntervalSince1970 / 86_400 + 2_440_587.5
        let T = (jd - 2_451_545.0) / 36_525

        // Moon's mean elements.
        let L0 = (218.316 + 481_267.8813 * T).truncatingRemainder(dividingBy: 360)
        let M = (134.963 + 477_198.8676 * T).truncatingRemainder(dividingBy: 360)
        let F = (93.272 + 483_202.0175 * T).truncatingRemainder(dividingBy: 360)

        let lambda = L0 + 6.289 * sin(M * toRad)          // ecliptic longitude
        let beta = 5.128 * sin(F * toRad)                 // ecliptic latitude
        let epsilon = 23.439 - 0.00000036 * (jd - 2_451_545.0)

        let sinDec = sin(beta * toRad) * cos(epsilon * toRad)
            + cos(beta * toRad) * sin(epsilon * toRad) * sin(lambda * toRad)
        let dec = asin(sinDec)

        let y = sin(lambda * toRad) * cos(epsilon * toRad)
            - tan(beta * toRad) * sin(epsilon * toRad)
        let x = cos(lambda * toRad)
        let ra = atan2(y, x)

        let latRad = latitude * toRad

        // Apparent altitude at rise/set, ~7.2 arcmin above the horizon,
        // accounting for parallax and refraction.
        let h0 = 0.125 * toRad

        let cosH = (sin(h0) - sin(latRad) * sin(dec)) / (cos(latRad) * cos(dec))

        if cosH < -1 {
            // Circumpolar: the moon never sets.
            return MoonTimes(moonrise: 0, moonset: nil, moonriseDirection: "", moonsetDirection: "")
        }
        if cosH > 1 {
            // The moon never rises.
            return MoonTimes(moonrise: nil, moonset: nil, moonriseDirection: "", moonsetDirection: "")
        }

        let H = acos(cosH)

        // Sidereal time at Greenwich at this moment, so the angle below is
        // how far the moon still has to turn before it stands due south.
        let gmst = (280.46061837 + 360.98564736629 * (jd - 2_451_545.0))
            .truncatingRemainder(dividingBy: 360)
        let toGo = (ra * toDeg - gmst - longitude + 720)
            .truncatingRemainder(dividingBy: 360)

        // The moon comes round every 24.84 hours, not 24. Count from the
        // clock time now to the nearest transit, before or after.
        let lunarDay = 24.84
        var until = toGo / 360 * lunarDay
        if until > lunarDay / 2 { until -= lunarDay }
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        let clock = Double(parts.hour ?? 0) + Double(parts.minute ?? 0) / 60
        let transit = clock + until
        let half = H * toDeg / 360 * lunarDay

        let rise = wrap24(transit - half)
        let set = wrap24(transit + half)

        // Azimuth at rise/set.
        let cosAz = min(max(sin(dec) / cos(latRad), -1), 1)
        let azRise = acos(cosAz) * toDeg
        let azSet = 360 - azRise

        return MoonTimes(
            moonrise: rise,
            moonset: set,
            moonriseDirection: compassPoint(azRise),
            moonsetDirection: compassPoint(azSet)
        )
    }

    /// The place on Earth with the moon straight overhead, in degrees, and
    /// the sidereal time at Greenwich that it was worked out with.
    static func moonSubpoint(_ date: Date) -> (latitude: Double, longitude: Double, siderealDegrees: Double) {
        let toRad = Double.pi / 180
        let jd = date.timeIntervalSince1970 / 86_400 + 2_440_587.5
        let T = (jd - 2_451_545.0) / 36_525

        // The same low-precision elements as moonTimes.
        let L0 = (218.316 + 481_267.8813 * T).truncatingRemainder(dividingBy: 360)
        let M = (134.963 + 477_198.8676 * T).truncatingRemainder(dividingBy: 360)
        let F = (93.272 + 483_202.0175 * T).truncatingRemainder(dividingBy: 360)
        let lambda = (L0 + 6.289 * sin(M * toRad)) * toRad
        let beta = 5.128 * sin(F * toRad) * toRad
        let epsilon = (23.439 - 0.00000036 * (jd - 2_451_545.0)) * toRad

        let dec = asin(sin(beta) * cos(epsilon) + cos(beta) * sin(epsilon) * sin(lambda))
        let ra = atan2(sin(lambda) * cos(epsilon) - tan(beta) * sin(epsilon), cos(lambda))

        var gmst = (280.46061837 + 360.98564736629 * (jd - 2_451_545.0)).truncatingRemainder(dividingBy: 360)
        if gmst < 0 { gmst += 360 }
        var longitude = (ra / toRad - gmst).truncatingRemainder(dividingBy: 360)
        if longitude > 180 { longitude -= 360 }
        if longitude < -180 { longitude += 360 }
        return (dec / toRad, longitude, gmst)
    }

    /// Current moon phase as a fraction 0–1. 0 = new moon, 0.5 = full moon.
    static func moonPhase(_ date: Date) -> Double {
        // Reference new moon: January 6, 2000 18:14 UTC.
        var components = DateComponents()
        components.year = 2000
        components.month = 1
        components.day = 6
        components.hour = 18
        components.minute = 14
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0)!
        guard let reference = utc.date(from: components) else { return 0 }

        let daysSinceReference = date.timeIntervalSince(reference) / 86_400
        let phase = daysSinceReference
            .truncatingRemainder(dividingBy: synodicPeriod)
            .adding(synodicPeriod)
            .truncatingRemainder(dividingBy: synodicPeriod)
        return phase / synodicPeriod
    }

    /// Fraction of the moon's disc that is lit, 0–1.
    static func moonIllumination(phase: Double) -> Double {
        abs(cos(phase * 2 * .pi) - 1) / 2
    }

    struct MoonPhaseName {
        var name: String
        var symbol: String
    }

    static func moonPhaseName(_ phase: Double) -> MoonPhaseName {
        switch phase {
        case ..<0.03, 0.97...: return MoonPhaseName(name: "New Moon", symbol: "\u{1F311}")
        case ..<0.22: return MoonPhaseName(name: "Waxing Crescent", symbol: "\u{1F312}")
        case ..<0.28: return MoonPhaseName(name: "First Quarter", symbol: "\u{1F313}")
        case ..<0.47: return MoonPhaseName(name: "Waxing Gibbous", symbol: "\u{1F314}")
        case ..<0.53: return MoonPhaseName(name: "Full Moon", symbol: "\u{1F315}")
        case ..<0.72: return MoonPhaseName(name: "Waning Gibbous", symbol: "\u{1F316}")
        case ..<0.78: return MoonPhaseName(name: "Last Quarter", symbol: "\u{1F317}")
        default: return MoonPhaseName(name: "Waning Crescent", symbol: "\u{1F318}")
        }
    }

    // MARK: - Helpers

    private static func wrap24(_ hour: Double) -> Double {
        let h = hour.truncatingRemainder(dividingBy: 24)
        return h < 0 ? h + 24 : h
    }

    private static func compassPoint(_ azimuth: Double) -> String {
        switch azimuth {
        case ..<22.5, 337.5...: return "N"
        case ..<67.5: return "NE"
        case ..<112.5: return "E"
        case ..<157.5: return "SE"
        case ..<202.5: return "S"
        case ..<247.5: return "SW"
        case ..<292.5: return "W"
        default: return "NW"
        }
    }
}

private extension Double {
    func adding(_ value: Double) -> Double { self + value }
}
