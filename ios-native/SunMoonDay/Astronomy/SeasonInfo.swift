import Foundation

enum Season: String, CaseIterable {
    case spring = "Spring"
    case summer = "Summer"
    case autumn = "Autumn"
    case winter = "Winter"

    var symbol: String {
        switch self {
        case .spring: return "\u{1F331}"
        case .summer: return "\u{2600}\u{FE0F}"
        case .autumn: return "\u{1F342}"
        case .winter: return "\u{2744}\u{FE0F}"
        }
    }
}

struct SeasonMarker: Identifiable {
    var name: String
    var month: Int
    var day: Int

    var id: String { name }

    var formatted: String {
        let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun",
                      "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        return "\(months[month - 1]) \(day)"
    }
}

struct SeasonInfo {
    var current: Season
    var next: Season
    var daysUntilNext: Int
    var seasonProgress: Int
    var daysIntoSeason: Int
    var seasonLength: Int
    var yearProgress: Double
    var dayOfYear: Int
    var daysInYear: Int
    var isSouthern: Bool
    var markers: [SeasonMarker]

    var hemisphere: String { isSouthern ? "Southern" : "Northern" }

    static func current(latitude: Double, date: Date) -> SeasonInfo {
        let isSouthern = latitude < 0
        let calendar = Calendar.current
        let year = calendar.component(.year, from: date)
        let currentSeason = season(latitude: latitude, date: date)

        let order: [Season] = isSouthern
            ? [.autumn, .winter, .spring, .summer]
            : [.spring, .summer, .autumn, .winter]

        let markers: [SeasonMarker] = isSouthern
            ? [SeasonMarker(name: "Autumn Equinox", month: 3, day: 20),
               SeasonMarker(name: "Winter Solstice", month: 6, day: 21),
               SeasonMarker(name: "Spring Equinox", month: 9, day: 22),
               SeasonMarker(name: "Summer Solstice", month: 12, day: 21)]
            : [SeasonMarker(name: "Spring Equinox", month: 3, day: 20),
               SeasonMarker(name: "Summer Solstice", month: 6, day: 21),
               SeasonMarker(name: "Autumn Equinox", month: 9, day: 22),
               SeasonMarker(name: "Winter Solstice", month: 12, day: 21)]

        let currentIndex = order.firstIndex(of: currentSeason) ?? 0
        let nextIndex = (currentIndex + 1) % 4
        let nextSeason = order[nextIndex]

        func markerDate(_ marker: SeasonMarker, _ markerYear: Int) -> Date {
            calendar.date(from: DateComponents(year: markerYear, month: marker.month, day: marker.day)) ?? date
        }

        var nextDate = markerDate(markers[nextIndex], year)
        if nextDate <= date { nextDate = markerDate(markers[nextIndex], year + 1) }

        var currentStart = markerDate(markers[currentIndex], year)
        if currentStart > date { currentStart = markerDate(markers[currentIndex], year - 1) }

        func daysBetween(_ a: Date, _ b: Date) -> Int {
            Int((abs(b.timeIntervalSince(a)) / 86_400).rounded())
        }

        let seasonLength = daysBetween(currentStart, nextDate)
        let daysIntoSeason = daysBetween(currentStart, date)
        let daysUntilNext = daysBetween(date, nextDate)
        let seasonProgress = seasonLength > 0
            ? min(Int((Double(daysIntoSeason) / Double(seasonLength) * 100).rounded()), 100)
            : 0

        let dayOfYear = Astronomy.dayOfYear(date)
        let daysInYear = Astronomy.daysInYear(date)
        let yearProgress = (Double(dayOfYear) / Double(daysInYear) * 1000).rounded() / 10

        return SeasonInfo(
            current: currentSeason,
            next: nextSeason,
            daysUntilNext: daysUntilNext,
            seasonProgress: seasonProgress,
            daysIntoSeason: daysIntoSeason,
            seasonLength: seasonLength,
            yearProgress: yearProgress,
            dayOfYear: dayOfYear,
            daysInYear: daysInYear,
            isSouthern: isSouthern,
            markers: markers
        )
    }

    static func season(latitude: Double, date: Date) -> Season {
        let isSouthern = latitude < 0
        let calendar = Calendar.current
        let month = calendar.component(.month, from: date)
        let day = calendar.component(.day, from: date)

        if (month == 3 && day >= 20) || month == 4 || month == 5 || (month == 6 && day < 21) {
            return isSouthern ? .autumn : .spring
        }
        if (month == 6 && day >= 21) || month == 7 || month == 8 || (month == 9 && day < 22) {
            return isSouthern ? .winter : .summer
        }
        if (month == 9 && day >= 22) || month == 10 || month == 11 || (month == 12 && day < 21) {
            return isSouthern ? .spring : .autumn
        }
        return isSouthern ? .summer : .winter
    }
}
