import SwiftUI

struct ContentView: View {
    @AppStorage(SettingsKey.cityIndex) private var cityIndex = City.defaultIndex
    @AppStorage(SettingsKey.backgroundMode) private var backgroundModeRaw = BackgroundMode.darkBlue.rawValue
    @AppStorage(SettingsKey.showWeather) private var showWeather = false

    @Environment(\.scenePhase) private var scenePhase

    @State private var now = Date()
    @State private var weather = WeatherService()
    @State private var presentedSheet: Sheet?

    private enum Sheet: String, Identifiable {
        case about, day, season, weather
        var id: String { rawValue }
    }

    private var city: City {
        City.all[min(max(cityIndex, 0), City.all.count - 1)]
    }

    private var backgroundMode: BackgroundMode {
        BackgroundMode(rawValue: backgroundModeRaw) ?? .darkBlue
    }

    // MARK: - Derived astronomy

    private var sunTimes: Astronomy.SunTimes {
        Astronomy.sunTimes(dayOfYear: Astronomy.dayOfYear(now), latitude: city.latitude)
    }

    private var moonTimes: Astronomy.MoonTimes {
        Astronomy.moonTimes(date: now, latitude: city.latitude, longitude: city.longitude)
    }

    private var moonPhase: Double {
        Astronomy.moonPhase(now)
    }

    private var decimalHours: Double {
        let components = Calendar.current.dateComponents([.hour, .minute, .second], from: now)
        return Double(components.hour ?? 0)
            + Double(components.minute ?? 0) / 60
            + Double(components.second ?? 0) / 3600
    }

    private var sky: Sky {
        SkyPalette.sky(
            for: backgroundMode,
            hour: decimalHours,
            sunrise: sunTimes.sunrise,
            sunset: sunTimes.sunset
        )
    }

    /// Earth's place on its orbit. In the Southern Hemisphere the whole orbit is
    /// turned half a year so the season labels line up with the local sky.
    private var orbitAngle: Double {
        let base = Astronomy.orbitAngle(now)
        return city.isSouthernHemisphere ? base + 180 : base
    }

    // MARK: - Body

    var body: some View {
        ZStack {
            sky.color
                .ignoresSafeArea()
                .animation(.easeInOut(duration: 0.5), value: sky.color)

            GeometryReader { geometry in
                let isShort = geometry.size.height < 750
                let dialWidth = geometry.size.width * (isShort ? 0.72 : 0.85)

                VStack(spacing: -16) {
                    Text(TimeFormatting.longDate(now))
                        .font(.system(size: isShort ? 34 : 42, weight: .ultraLight))
                        .foregroundStyle(sky.dateColor)
                        .padding(.top, 8)
                        .padding(.bottom, 24)

                    EarthDialView(
                        sunrise: sunTimes.sunrise,
                        sunset: sunTimes.sunset,
                        moonPhase: moonPhase,
                        sky: sky,
                        weatherSymbol: showWeather ? weather.symbolName : nil,
                        isPaused: scenePhase != .active,
                        onTapDial: { presentedSheet = .day },
                        onTapWeather: { presentedSheet = .weather }
                    )
                    .frame(width: dialWidth, height: dialWidth)

                    OrbitView(
                        orbitAngle: orbitAngle,
                        sky: sky,
                        isSouthernHemisphere: city.isSouthernHemisphere,
                        onTapSun: { presentedSheet = .season }
                    )
                    .frame(width: dialWidth, height: dialWidth)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            }

            infoButton
        }
        // Keeps the status bar legible when the daylight sky turns white.
        .preferredColorScheme(sky.isBright ? .light : .dark)
        .task(id: tickID) { await tick() }
        .onChange(of: cityIndex) { reloadWeather() }
        .onChange(of: showWeather) { reloadWeather() }
        .task { reloadWeather() }
        .sheet(item: $presentedSheet) { sheet in
            switch sheet {
            case .about:
                AboutSheet(
                    cityIndex: $cityIndex,
                    backgroundMode: Binding(
                        get: { backgroundMode },
                        set: { backgroundModeRaw = $0.rawValue }
                    ),
                    showWeather: $showWeather,
                    sunTimes: sunTimes,
                    moonTimes: moonTimes
                )
            case .day:
                DayInfoSheet(
                    date: now,
                    city: city,
                    sunTimes: sunTimes,
                    moonTimes: moonTimes,
                    moonPhase: moonPhase
                )
            case .season:
                SeasonInfoSheet(
                    info: SeasonInfo.current(latitude: city.latitude, date: now),
                    year: Calendar.current.component(.year, from: now)
                )
            case .weather:
                WeatherSheet(cityName: city.name, periods: weather.periods)
            }
        }
    }

    private var infoButton: some View {
        VStack {
            Spacer()
            HStack {
                Spacer()
                Button {
                    presentedSheet = .about
                } label: {
                    Text("i")
                        .font(.custom("Georgia", size: 16).italic())
                        .foregroundStyle(sky.chromeColor)
                        .frame(width: 28, height: 28)
                        .overlay(Circle().stroke(sky.chromeBorderColor, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
                .accessibilityLabel("About and settings")
            }
        }
        .padding(.trailing, 16)
        .padding(.bottom, 20)
    }

    // MARK: - Clock

    /// Changing this restarts the ticking task when the app returns to the
    /// foreground.
    private var tickID: ScenePhase { scenePhase }

    private func tick() async {
        guard scenePhase == .active else { return }
        now = Date()
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(1))
            if Task.isCancelled { break }
            now = Date()
        }
    }

    private func reloadWeather() {
        if showWeather {
            weather.load(for: city)
        } else {
            weather.clear()
        }
    }
}

#Preview {
    ContentView()
}
