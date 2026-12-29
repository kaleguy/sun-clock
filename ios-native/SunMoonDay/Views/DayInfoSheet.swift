import SwiftUI

/// Sun and moon detail for the selected day and city.
struct DayInfoSheet: View {
    let date: Date
    let city: City
    let sunTimes: Astronomy.SunTimes
    let moonTimes: Astronomy.MoonTimes
    let moonPhase: Double

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SheetChrome {
            // The time now, in the reader's own 12- or 24-hour style.
            Text(date.formatted(date: .omitted, time: .shortened))
                .font(.system(size: 40, weight: .ultraLight))
                .monospacedDigit()
                .foregroundStyle(.white.opacity(0.9))
                .padding(.bottom, 6)
                .accessibilityLabel("Time \(date.formatted(date: .omitted, time: .shortened))")

            Text(TimeFormatting.weekdayDate(date))
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.white.opacity(0.9))

            Text(city.name)
                .font(.system(size: 14))
                .foregroundStyle(.white.opacity(0.4))
                .padding(.top, 4)

            SheetDivider()

            SectionLabel(text: "Sun")
                .padding(.bottom, 12)

            EventRow(
                symbol: "\u{2600}\u{FE0F}",
                tint: Color(red: 0xF4 / 255, green: 0xA2 / 255, blue: 0x61 / 255),
                label: "Sunrise",
                value: TimeFormatting.clockTime(sunTimes.sunrise)
            )

            EventRow(
                symbol: "\u{1F305}",
                tint: Color(red: 0xE7 / 255, green: 0x6F / 255, blue: 0x51 / 255),
                label: "Sunset",
                value: TimeFormatting.clockTime(sunTimes.sunset)
            )

            DetailRow(
                label: "Day length",
                value: TimeFormatting.duration(hours: sunTimes.dayLength)
            )

            SheetDivider()

            HStack {
                SectionLabel(text: "Moon")
                Spacer()
                HStack(spacing: 6) {
                    Text(phaseName.symbol)
                        .font(.system(size: 20))
                    Text(phaseName.name)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.white.opacity(0.85))
                }
            }
            .padding(.bottom, 12)

            EventRow(
                symbol: "\u{1F319}",
                tint: Color(red: 0xA0 / 255, green: 0xAE / 255, blue: 0xC0 / 255),
                label: "Moonrise",
                value: TimeFormatting.clockTime(moonTimes.moonrise),
                detail: moonTimes.moonriseDirection
            )

            EventRow(
                symbol: "\u{1F311}",
                tint: Color(red: 0x71 / 255, green: 0x80 / 255, blue: 0x96 / 255),
                label: "Moonset",
                value: TimeFormatting.clockTime(moonTimes.moonset),
                detail: moonTimes.moonsetDirection
            )

            DetailRow(
                label: "Illumination",
                value: "\(Int((Astronomy.moonIllumination(phase: moonPhase) * 100).rounded()))%"
            )

            CloseButton { dismiss() }
        }
    }

    private var phaseName: Astronomy.MoonPhaseName {
        Astronomy.moonPhaseName(moonPhase)
    }
}
