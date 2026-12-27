import SwiftUI

/// About, location picker and display settings.
struct AboutSheet: View {
    @Binding var cityIndex: Int
    @Binding var backgroundMode: BackgroundMode
    @Binding var showWeather: Bool

    let sunTimes: Astronomy.SunTimes
    let moonTimes: Astronomy.MoonTimes

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    var body: some View {
        SheetChrome {
            Text("Sun Moon Day")
                .font(.system(size: 28, weight: .ultraLight))
                .foregroundStyle(.white.opacity(0.6))
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.bottom, 16)

            locationPicker
                .padding(.bottom, 20)

            riseAndSetTimes
                .padding(.bottom, 24)

            Text("A real-time astronomical clock showing the time of day, Earth's position in its yearly orbit around the Sun, and the current moon phase.")
                .font(.system(size: 16, weight: .light))
                .foregroundStyle(.white.opacity(0.7))
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.bottom, 16)

            Text("Part of a family of apps for staying in touch with present experience.")
                .font(.system(size: 16, weight: .light))
                .foregroundStyle(.white.opacity(0.4))
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.bottom, 28)

            trilogLink
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.bottom, 28)

            settings

            Text("v\(Self.appVersion) © \(String(Calendar.current.component(.year, from: .now))) Joseph Orr")
                .font(.system(size: 12))
                .foregroundStyle(.white.opacity(0.2))
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, 24)

            CloseButton { dismiss() }
        }
    }

    // MARK: - Pieces

    private var locationPicker: some View {
        Picker("Location", selection: $cityIndex) {
            ForEach(Array(City.all.enumerated()), id: \.offset) { index, city in
                Text(city.name).tag(index)
            }
        }
        .pickerStyle(.menu)
        .tint(.white.opacity(0.6))
        .frame(maxWidth: .infinity, alignment: .center)
    }

    private var riseAndSetTimes: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("sunrise \(TimeFormatting.clockTime(sunTimes.sunrise))")
            Text("sunset \(TimeFormatting.clockTime(sunTimes.sunset))")
            Text("moonrise \(TimeFormatting.clockTime(moonTimes.moonrise)) \(moonTimes.moonriseDirection)")
            Text("moonset \(TimeFormatting.clockTime(moonTimes.moonset)) \(moonTimes.moonsetDirection)")
        }
        .font(.system(size: 14, weight: .light))
        .foregroundStyle(.white.opacity(0.4))
        .frame(maxWidth: .infinity, alignment: .center)
    }

    private var trilogLink: some View {
        Button {
            let appStore = URL(string: "itms-apps://itunes.apple.com/app/id6754526159")!
            let web = URL(string: "https://apps.apple.com/us/app/trilog/id6754526159")!
            openURL(appStore) { accepted in
                if !accepted { openURL(web) }
            }
        } label: {
            Text("Try TriLog — Mindful Journaling")
                .font(.system(size: 15, weight: .light))
                .foregroundStyle(.white.opacity(0.6))
                .padding(.horizontal, 24)
                .padding(.vertical, 12)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(.white.opacity(0.2), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }

    private var settings: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                Text("Background:")
                    .font(.system(size: 14))
                    .foregroundStyle(.white.opacity(0.4))
                Button {
                    backgroundMode = backgroundMode.next
                } label: {
                    Text(backgroundMode.title)
                        .font(.system(size: 14))
                        .foregroundStyle(.white.opacity(0.6))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 6)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(.white.opacity(0.2), lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
            }

            VStack(spacing: 4) {
                HStack(spacing: 12) {
                    Text("Weather:")
                        .font(.system(size: 14))
                        .foregroundStyle(.white.opacity(0.4))
                    Button {
                        showWeather.toggle()
                    } label: {
                        Text(showWeather ? "On" : "Off")
                            .font(.system(size: 14))
                            .foregroundStyle(.white.opacity(0.6))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 6)
                            .overlay(
                                RoundedRectangle(cornerRadius: 6)
                                    .stroke(.white.opacity(0.2), lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                }
                Text("US cities only (NOAA)")
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.25))
            }
        }
        .frame(maxWidth: .infinity, alignment: .center)
    }

    static var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "2.0.0"
    }
}
