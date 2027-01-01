import SwiftUI

struct ContentView: View {
    @AppStorage(SettingsKey.cityIndex) private var cityIndex = City.defaultIndex
    @AppStorage(SettingsKey.backgroundMode) private var backgroundModeRaw = BackgroundMode.darkBlue.rawValue
    @AppStorage(SettingsKey.showWeather) private var showWeather = false
    @AppStorage(SettingsKey.page) private var page = AppPage.clock
    @AppStorage(SettingsKey.noonAtTop) private var noonAtTop = false

    @AppStorage(SettingsKey.keepAwake) private var keepAwake = false

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.horizontalSizeClass) private var widthClass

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

    /// Sunrise and sunset as the clock reads them, for the tree screen, whose
    /// sun has to be at the top of the dial when the real one is overhead.
    private var clockSunTimes: Astronomy.SunTimes {
        let solar = sunTimes
        guard solar.dayLength > 0, solar.dayLength < 24 else { return solar }
        let shift = Astronomy.solarNoonShift(date: now, longitude: city.longitude)
        return Astronomy.SunTimes(sunrise: solar.sunrise + shift, sunset: solar.sunset + shift)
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
        GeometryReader { proxy in
            // An iPad on its side has room for all three screens at once.
            let sideBySide = widthClass == .regular && proxy.size.width > proxy.size.height

            ZStack {
                sky.color
                    .ignoresSafeArea()
                    .animation(.easeInOut(duration: 0.5), value: sky.color)

                if sideBySide {
                    // The tree's sky and the globe's space run to the edges
                    // of the display; the first screen keeps clear of them.
                    HStack(spacing: 0) {
                        clockScreen
                            .padding(proxy.safeAreaInsets)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        columnRule
                        treeScreen
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .clipped()
                        columnRule
                        globeScreen(isActive: scenePhase == .active)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .clipped()
                    }
                    .ignoresSafeArea()
                } else {
                    TabView(selection: $page) {
                        clockScreen
                            .tag(AppPage.clock)
                        treeScreen
                            .tag(AppPage.tree)
                        globeScreen(isActive: page == .globe && scenePhase == .active)
                            .tag(AppPage.globe)
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))
                    // The tree screen's sky runs to the edges of the display.
                    .ignoresSafeArea()

                    pageIndicator
                }
            }
        }
        // Keeps the status bar legible when the daylight sky turns white.
        .preferredColorScheme(sky.isBright ? .light : .dark)
        .task(id: tickID) { await tick() }
        .onChange(of: cityIndex) { reloadWeather() }
        .onChange(of: showWeather) { reloadWeather() }
        .task { reloadWeather() }
        .task {
            UIDevice.current.isBatteryMonitoringEnabled = true
            updateIdleTimer()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIDevice.batteryStateDidChangeNotification)) { _ in
            updateIdleTimer()
        }
        .onChange(of: keepAwake) { updateIdleTimer() }
        .onChange(of: scenePhase) { updateIdleTimer() }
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
                    noonAtTop: $noonAtTop,
                    keepAwake: $keepAwake,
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

    // MARK: - Screens

    /// The date, the day dial and the orbit: the app's original single screen.
    private var clockScreen: some View {
        ZStack {
            GeometryReader { geometry in
                let size = geometry.size
                let isShort = size.height < 750
                // The day dial runs from edge to edge. The orbit below takes
                // what height is left, and is never wider than it used to be.
                let dateSize: CGFloat = isShort ? 24 : 28
                let dateBlock = dateSize * 1.2 + 26
                // Room at the foot for the page dots and the info button.
                let foot: CGFloat = 44
                let dialWidth = min(size.width, size.height * 0.52)
                let orbitWidth = min(size.width * 0.85, max(170, size.height - dateBlock - dialWidth - foot))

                VStack(spacing: 0) {
                    Text(TimeFormatting.longDate(now))
                        .font(.system(size: dateSize, weight: .ultraLight))
                        .foregroundStyle(sky.dateColor)
                        .padding(.top, 8)
                        .padding(.bottom, 18)

                    EarthDialView(
                        sunrise: sunTimes.sunrise,
                        sunset: sunTimes.sunset,
                        moonPhase: moonPhase,
                        sky: sky,
                        weatherSymbol: showWeather ? weather.symbolName : nil,
                        noonAtTop: noonAtTop,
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
                    .frame(width: orbitWidth, height: orbitWidth)
                }
                .padding(.bottom, foot)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            }

            infoButton
        }
    }

    private var treeScreen: some View {
        TreeScreen(
            hour: decimalHours, sunTimes: clockSunTimes, moonPhase: moonPhase, sky: sky,
            latitude: city.latitude, dayOfYear: Astronomy.dayOfYear(now), moonTimes: moonTimes,
            onTapMoon: { presentedSheet = .day }
        )
    }

    private func globeScreen(isActive: Bool) -> some View {
        GlobeScreen(date: now, city: city, isActive: isActive)
    }

    /// A hairline between the screens when they stand side by side.
    private var columnRule: some View {
        Rectangle()
            .fill(Color.white.opacity(0.14))
            .frame(width: 1)
    }

    // MARK: - Chrome

    /// A pair of dots hinting that the screens can be swiped. Drawn over the
    /// pager so it stays put while the pages move.
    private var pageIndicator: some View {
        VStack {
            Spacer()
            HStack(spacing: 8) {
                ForEach(AppPage.allCases) { item in
                    Circle()
                        .fill(sky.chromeColor.opacity(item == page ? 1 : 0.4))
                        .frame(width: 6, height: 6)
                }
            }
            .animation(.easeInOut(duration: 0.2), value: page)
            .padding(.bottom, 28)
            // The pager itself is already an accessibility page control.
            .accessibilityHidden(true)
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

    /// With the option on, the display stays lit for as long as the device
    /// is on power; on battery it sleeps as usual.
    private func updateIdleTimer() {
        let state = UIDevice.current.batteryState
        let onPower = state == .charging || state == .full
        UIApplication.shared.isIdleTimerDisabled = keepAwake && onPower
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
