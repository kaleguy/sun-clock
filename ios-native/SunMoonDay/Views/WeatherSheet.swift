import SwiftUI

/// The NOAA/NWS forecast for the selected city.
struct WeatherSheet: View {
    let cityName: String
    let periods: [ForecastPeriod]

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SheetChrome {
            Text("\(cityName) Forecast")
                .font(.system(size: 22, weight: .ultraLight))
                .foregroundStyle(.white.opacity(0.6))
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.bottom, 20)

            ForEach(periods) { period in
                VStack(alignment: .leading, spacing: 4) {
                    Text(period.name)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.8))
                    Text(period.summary)
                        .font(.system(size: 14, weight: .light))
                        .foregroundStyle(.white.opacity(0.6))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.bottom, 14)
                .accessibilityElement(children: .combine)
            }

            Text("Source: NOAA/NWS")
                .font(.system(size: 12))
                .foregroundStyle(.white.opacity(0.25))
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, 10)

            CloseButton { dismiss() }
        }
    }
}
