import Foundation

enum TimeFormatting {
    /// Formats an hour-of-day (0..<24, fractional) using the reader's own
    /// 12- or 24-hour preference. `nil` means the event doesn't happen today.
    static func clockTime(_ hour: Double?) -> String {
        guard let hour, hour.isFinite else { return "--:--" }

        let totalMinutes = Int((hour * 60).rounded(.down))
        let hours = (totalMinutes / 60) % 24
        let minutes = totalMinutes % 60

        var components = DateComponents()
        components.hour = hours
        components.minute = minutes
        components.day = 1
        components.month = 1
        components.year = 2000

        guard let date = Calendar.current.date(from: components) else { return "--:--" }
        return formatter.string(from: date)
    }

    private static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.setLocalizedDateFormatFromTemplate("jmm")
        return formatter
    }()

    /// "3h 42m"
    static func duration(hours: Double) -> String {
        guard hours.isFinite, hours > 0 else { return "—" }
        let whole = Int(hours)
        let minutes = Int((hours - Double(whole)) * 60)
        return "\(whole)h \(minutes)m"
    }

    static func longDate(_ date: Date) -> String {
        date.formatted(.dateTime.month(.wide).day().year())
    }

    static func weekdayDate(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.wide).month(.wide).day().year())
    }
}
