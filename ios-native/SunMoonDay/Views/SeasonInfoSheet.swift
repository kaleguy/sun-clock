import SwiftUI

/// Where the year has got to: the current season, its progress, and the dates
/// of the equinoxes and solstices.
struct SeasonInfoSheet: View {
    let info: SeasonInfo
    let year: Int

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SheetChrome {
            HStack(spacing: 10) {
                Text(info.current.symbol)
                    .font(.system(size: 28))
                Text(info.current.rawValue)
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(.white.opacity(0.9))
            }

            Text("\(info.hemisphere) Hemisphere")
                .font(.system(size: 13))
                .foregroundStyle(.white.opacity(0.4))
                .padding(.top, 4)
                .padding(.bottom, 16)

            ProgressRow(
                label: "Season progress",
                percent: Double(info.seasonProgress),
                caption: "Day \(info.daysIntoSeason) of \(info.seasonLength)",
                tint: Color(red: 0x34 / 255, green: 0xC7 / 255, blue: 0x59 / 255)
            )

            SheetDivider()

            DetailRow(
                label: "Next season",
                value: "\(info.next.symbol) \(info.next.rawValue)"
            )
            DetailRow(
                label: "Days until \(info.next.rawValue.lowercased())",
                value: "\(info.daysUntilNext)"
            )

            SheetDivider()

            ProgressRow(
                label: "Year progress",
                percent: info.yearProgress,
                caption: "Day \(info.dayOfYear) of \(info.daysInYear)",
                tint: Color(red: 0x00 / 255, green: 0x7A / 255, blue: 0xFF / 255)
            )

            SheetDivider()

            SectionLabel(text: "Season Dates \(String(year))")
                .padding(.bottom, 10)

            ForEach(info.markers) { marker in
                HStack {
                    Text(marker.name)
                        .font(.system(size: 14))
                        .foregroundStyle(.white.opacity(0.85))
                    Spacer()
                    Text(marker.formatted)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.white.opacity(0.5))
                }
                .padding(.vertical, 4)
            }

            CloseButton { dismiss() }
        }
    }
}
