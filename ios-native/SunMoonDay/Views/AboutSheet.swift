import SwiftUI

/// About, location picker and display settings.
struct AboutSheet: View {
    @Binding var cityIndex: Int
    @Binding var backgroundMode: BackgroundMode
    @Binding var showWeather: Bool
    @Binding var noonAtTop: Bool
    @Binding var keepAwake: Bool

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

            Text("A real-time astronomical clock showing the time of day, Earth's position in its yearly orbit around the Sun, and the current moon phase. There are three screens: swipe left and right to move between them. On an iPad turned on its side, all three are shown together.")
                .font(.system(size: 16, weight: .light))
                .foregroundStyle(.white.opacity(0.7))
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.bottom, 24)

            guide
                .padding(.bottom, 24)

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

    // MARK: - How it works

    private var guide: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionLabel(text: "The day and the year")
                .padding(.bottom, 8)
            guideText("The dial is a 24-hour clock, and its hand goes round once a day. The gold part is today's daylight, from sunrise to sunset; the dark part, with the stars, is the night. Daylight sits at the bottom, or at the top if you choose that under Day dial below.")
            guideText("Ordinary clock time is on the rim of the dial: the larger dot is the hour and the smaller one the minute, with twelve at the top.")
            guideText("The moon travels the ring once a month and shows its phase as it goes. The four small moons on the ring mark new at the top, first quarter on the right, full at the bottom and last quarter on the left.")
            guideText("Underneath, the Earth goes round the Sun once a year, through the four seasons.")
            guideText("Tap the dial for the time and the day's sun and moon times. Tap the Sun for the seasons.")

            SheetDivider()

            SectionLabel(text: "The tree")
                .padding(.bottom, 8)
            guideText("The tree grows from sunrise until midday, stands full until sunset, then draws in through the evening and folds away overnight. The light on it follows the sun.")
            guideText("Behind it is a 24-hour face with midday at the top: blue sky for the hours of daylight, black for the night. The sun rides the ring and marks the hour. After sunset a small ember takes its place.")
            guideText("Tap the sun or the ember for a clock. Tap the moon for moonrise and moonset. The small arrow at the lower right of the ring plays the whole day through.")
            guideText("The first strip below the tree is the year: the band of sky is each day's daylight, with a sun on today. The second is today from midnight to midnight, with the sun and the moon rising and setting over the horizon.")

            SheetDivider()

            SectionLabel(text: "The globe")
                .padding(.bottom, 8)
            guideText("The Earth as it is lit right now: daylight on the side facing the sun, city lights on the night side, and dusk along the line between them. The gold dot is your city.")
            guideText("Drag the globe to turn it and pinch to zoom. Tap the city's name, or the small target at the globe's lower right, to turn it back to your city. To change screens, swipe above or below the globe.")
            guideText("The sliders icon at the globe's lower left opens five options at the top of the screen.")
            guideText("Clouds lays the cloud cover over the daylit side.")
            guideText("Moon brings out the moon and stands back to make room for it. It is over the right part of the Earth and lit by the same sun, so it shows its true phase; turn the globe to find it when it is round the far side. It is drawn its true size but far closer than the real one, which would be thirty Earths away.")
            guideText("Equator draws a fine line round the middle of the Earth.")
            guideText("Spin sets the globe turning by itself with the pole upright, once a minute. While it spins it can't be dragged, and the screens can be swiped anywhere.")
            guideText("Orbit plays a month through in two minutes, from fifteen days ago to fifteen days ahead, to show the moon going once round the Earth and through its phases. The line above the globe shows the day it has reached, with today in the middle. The view stays still against the sun, so the Earth turns once for each day. Tap Orbit again to stop.")
            guideText("Imagery: NASA Blue Marble, Black Marble and Lunar Reconnaissance Orbiter.")
        }
    }

    private func guideText(_ string: String) -> some View {
        Text(string)
            .font(.system(size: 15, weight: .light))
            .foregroundStyle(.white.opacity(0.6))
            .fixedSize(horizontal: false, vertical: true)
            .padding(.bottom, 10)
    }

    private var settings: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                Text("Day dial:")
                    .font(.system(size: 14))
                    .foregroundStyle(.white.opacity(0.4))
                Button {
                    noonAtTop.toggle()
                } label: {
                    Text(noonAtTop ? "Daylight at top" : "Daylight at bottom")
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

            VStack(spacing: 4) {
                HStack(spacing: 12) {
                    Text("Keep screen on:")
                        .font(.system(size: 14))
                        .foregroundStyle(.white.opacity(0.4))
                    Button {
                        keepAwake.toggle()
                    } label: {
                        Text(keepAwake ? "On" : "Off")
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
                Text("Only while plugged in")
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
