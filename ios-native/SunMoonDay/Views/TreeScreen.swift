import SwiftUI

/// The second screen: a tree on a dial that grows through the day and folds
/// back in overnight. Behind it, filling the screen, is a 24-hour face: the
/// daylight hours are a wedge of sky meeting the night at the dial's centre.
///
/// The small play control at the lower right of the dial runs the day
/// through from the present moment.
struct TreeScreen: View {
    /// The real time of day, in decimal hours.
    var hour: Double
    var sunTimes: Astronomy.SunTimes
    /// 0 new, 0.5 full.
    var moonPhase: Double
    var sky: Sky
    /// For the year band: where on Earth, and the day of the year.
    var latitude: Double = 40.7
    var dayOfYear: Int = 1
    /// For the strip of today's sky; without it the strip is left out.
    var moonTimes: Astronomy.MoonTimes?
    var onTapMoon: () -> Void = {}

    /// Set while the day is being played through; nil follows the real time.
    @State private var scrubHour: Double? = Self.launchHour
    @State private var showLeaves = Self.launchLeaves
    @State private var scrubPhase: Double? = Self.launchPhase
    /// The run through the day, while it is playing.
    @State private var cycle: Task<Void, Never>?

    /// The little clock card, opened by tapping the sun or the night ember.
    @State private var showClock = UserDefaults.standard.bool(forKey: "treeClock")

    private var shownPhase: Double { scrubPhase ?? moonPhase }
    private var daylight: Double {
        SkyLight.share(hour: shownHour, sunrise: sunTimes.sunrise, sunset: sunTimes.sunset)
    }

    private var shownHour: Double { scrubHour ?? hour }

    /// The tree is lit from wherever the sun stands on the ring; as the sky
    /// darkens the light swings round to the moon, upper right.
    private var light: TreeLight {
        let noon = (sunTimes.sunrise + sunTimes.sunset) / 2
        let sun = polarToCartesian(.zero, radius: 1, angle: hourToAngle(shownHour + 24 - noon))
        let day = daylight
        let x = lerp(0.53, Double(sun.x), day), y = lerp(-0.85, Double(sun.y), day)
        let length = max(0.0001, hypot(x, y))
        return TreeLight(direction: CGVector(dx: x / length, dy: y / length), day: day)
    }

    private var growth: Double {
        TreeGrowth.share(hour: shownHour, sunrise: sunTimes.sunrise, sunset: sunTimes.sunset)
    }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let radius = min(size.width, size.height) * 0.44
            // The dial sits high, leaving the foot of the screen for the year.
            let centre = CGPoint(x: size.width / 2, y: size.height * 0.40)
            let foot = centre.y + radius

            ZStack {
                // Night and day run to the edges of the screen; the dial is
                // only a ring drawn over them, with the sun riding on it.
                DialFace(
                    hour: shownHour, sunrise: sunTimes.sunrise, sunset: sunTimes.sunset,
                    centre: centre, radius: radius
                )

                TreeView(growth: growth, palette: TreePalette(), showLeaves: showLeaves, light: light)
                    .clipShape(Circle())
                    .frame(width: radius * 2, height: radius * 2)
                    .position(centre)

                // The moon keeps one place in the sky, upper right, and
                // shows the phase. It is out only while the sky is dark.
                // Tapping it opens the day's sun and moon times.
                Button(action: onTapMoon) {
                    MoonBadge(phase: shownPhase)
                        .frame(width: radius * 0.25, height: radius * 0.25)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .opacity(moonShown)
                .allowsHitTesting(moonShown > 0.5)
                .accessibilityHidden(moonShown < 0.5)
                .accessibilityLabel("Moon: \(Astronomy.moonPhaseName(shownPhase).name)")
                .accessibilityHint("Shows moonrise and moonset")
                .position(moonPlace(centre: centre, radius: radius))

                // The sun, or the ember that stands in for it at night, opens
                // a small clock showing the time on an ordinary dial.
                Button {
                    withAnimation(.easeOut(duration: 0.2)) { showClock.toggle() }
                } label: {
                    Color.clear
                        .frame(width: max(48, radius * 0.34), height: max(48, radius * 0.34))
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Time")
                .accessibilityValue(spokenTime)
                .accessibilityHint("Shows a clock")
                .position(polarToCartesian(centre, radius: radius, angle: sunAngle))

                if showClock {
                    // Anywhere else puts the card away again.
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture { withAnimation(.easeOut(duration: 0.2)) { showClock = false } }
                        .accessibilityHidden(true)

                    ClockCard(hour: shownHour)
                        .frame(width: radius * 0.72, height: radius * 0.72)
                        .position(x: centre.x - radius * 0.80, y: centre.y - radius * 1.27)
                        .onTapGesture { withAnimation(.easeOut(duration: 0.2)) { showClock = false } }
                        .transition(.scale(scale: 0.6).combined(with: .opacity))
                        .accessibilityLabel("Clock")
                        .accessibilityValue(spokenTime)
                }

                // Below the dial, the year: how much daylight each day has.
                YearBand(latitude: latitude, dayOfYear: dayOfYear)
                    .frame(width: size.width - 48, height: radius * 0.60)
                    .position(x: size.width / 2, y: foot + (size.height - foot) * 0.27)

                // And below that, today: the moon and sun over the horizon.
                if let moonTimes {
                    SkyStrip(hour: shownHour, sunTimes: sunTimes, moonTimes: moonTimes, moonPhase: shownPhase)
                        .frame(width: size.width - 48, height: radius * 0.60)
                        .position(x: size.width / 2, y: foot + (size.height - foot) * 0.61)
                }

                // A quiet control at the lower right of the dial plays the
                // whole day through, starting and ending at the present.
                Button(action: toggleCycle) {
                    Image(systemName: cycle == nil ? "play.fill" : "stop.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.38))
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(cycle == nil ? "Play the day" : "Stop")
                .accessibilityHint("Runs through twenty-four hours from now")
                .position(x: centre.x + radius * 0.86, y: centre.y + radius * 0.86)
            }
        }
        .ignoresSafeArea()
        .onAppear {
            if UserDefaults.standard.bool(forKey: "treeCycle"), cycle == nil { toggleCycle() }
        }
        .onDisappear {
            cycle?.cancel()
            cycle = nil
        }
    }

    /// Where the sun, or its ember, stands on the ring.
    private var sunAngle: Double {
        hourToAngle(shownHour + 24 - (sunTimes.sunrise + sunTimes.sunset) / 2)
    }

    /// The time in words, for VoiceOver only; nothing on screen shows digits.
    private var spokenTime: String {
        let minutes = Int((shownHour * 60).rounded()) % 1440
        let h = minutes / 60, m = minutes % 60
        return String(format: "%d:%02d %@", h % 12 == 0 ? 12 : h % 12, m, h < 12 ? "AM" : "PM")
    }

    /// Up and to the right of the dial, kept inside the sky when the days
    /// are short and the wedge is narrow.
    private func moonPlace(centre: CGPoint, radius: Double) -> CGPoint {
        let halfSky = sunTimes.dayLength / 24 * 180
        let lean = min(32, halfSky * 0.6) * .pi / 180
        return CGPoint(x: centre.x + radius * 1.5 * sin(lean), y: centre.y - radius * 1.5 * cos(lean))
    }

    /// 1 at night, fading out with the stars as the sky lightens.
    private var moonShown: Double {
        let t = min(max(daylight * 2.5, 0), 1)
        return 1 - t * t * (3 - 2 * t)
    }

    // MARK: - Scrubber

    // MARK: A day in a few seconds

    /// Runs the dial through twenty-four hours from the present moment and
    /// comes to rest where it began. Tapping again stops it.
    private func toggleCycle() {
        if let running = cycle {
            running.cancel()
            cycle = nil
            scrubHour = nil
            return
        }
        let start = hour
        cycle = Task { @MainActor in
            let began = Date()
            let duration = 18.0
            while !Task.isCancelled {
                let p = Date().timeIntervalSince(began) / duration
                if p >= 1 { break }
                // Eases away from now and back into it.
                let eased = p * p * (3 - 2 * p) * 0.35 + p * 0.65
                scrubHour = (start + 24 * eased).truncatingRemainder(dividingBy: 24)
                try? await Task.sleep(nanoseconds: 16_000_000)
            }
            if !Task.isCancelled {
                scrubHour = nil
                cycle = nil
            }
        }
    }

    /// Overridden only by launch arguments (-treeHour, -treeMoon, -treeLeaves,
    /// -treeClock, -treeCycle), for reviewing the tree's stages.
    private static var launchHour: Double? {
        guard UserDefaults.standard.object(forKey: "treeHour") != nil else { return nil }
        return UserDefaults.standard.double(forKey: "treeHour")
    }

    private static var launchPhase: Double? {
        guard UserDefaults.standard.object(forKey: "treeMoon") != nil else { return nil }
        return UserDefaults.standard.double(forKey: "treeMoon")
    }

    private static var launchLeaves: Bool {
        guard UserDefaults.standard.object(forKey: "treeLeaves") != nil else { return true }
        return UserDefaults.standard.bool(forKey: "treeLeaves")
    }
}

// MARK: - The sky behind the tree

/// A 24-hour face with noon at the top and midnight at the bottom, filling
/// the screen: a daylight wedge from sunrise to sunset meets the black of
/// night at the centre of the dial, where the boughs spring from. The sky
/// is a dim blue with stars through the night and brightens to sky blue once
/// the sun is up. The dial itself is a thin ring. A woodcut sun travels round
/// it and rises from behind the night as from behind hills.
private struct DialFace: View {
    var hour: Double
    var sunrise: Double
    var sunset: Double
    var centre: CGPoint
    var radius: Double

    private static let night = Color.black
    private static let dayDim = Color(red: 0.12, green: 0.22, blue: 0.46)
    private static let dayBright = Color(red: 0.42, green: 0.68, blue: 0.94)
    private static let silver = Color(red: 0.87, green: 0.89, blue: 0.91)
    private static let sunLow = Color(red: 1.0, green: 0.62, blue: 0.30)
    private static let sunHigh = Color(red: 1.0, green: 0.93, blue: 0.62)

    private var daylight: Double {
        SkyLight.share(hour: hour, sunrise: sunrise, sunset: sunset)
    }

    var body: some View {
        Canvas { context, size in
            let far = hypot(size.width, size.height)
            let everything = Path(CGRect(origin: .zero, size: size))
            let ring = Path(ellipseIn: CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2))
            let ringColour = Color.white.opacity(0.32)

            // The sky is everywhere to begin with; the night is laid over it
            // afterwards, like a range of hills the sun rises from behind.
            context.fill(everything, with: .color(Self.dayDim.mixed(with: Self.dayBright, daylight)))

            // Stars come out in the sky as the daylight goes.
            let dark = 1 - smooth(daylight * 2.5)
            if dark > 0 {
                var stars = Path()
                for star in Self.stars where star.y * size.height < centre.y {
                    let at = CGPoint(x: star.x * size.width, y: star.y * size.height)
                    if star.points {
                        stars.addPath(Self.starPath(at: at, radius: radius * star.size))
                    } else {
                        let r = radius * star.size
                        stars.addEllipse(in: CGRect(x: at.x - r, y: at.y - r, width: r * 2, height: r * 2))
                    }
                }
                context.fill(stars, with: .color(Self.silver.opacity(0.9 * dark)))
            }

            context.stroke(ring, with: .color(ringColour), lineWidth: 1.5)

            // The sun, on the ring at the hour: orange at the horizon, gold
            // as it climbs to the top at midday. Below the horizon it is
            // simply behind the night.
            WoodcutSun.draw(
                in: &context,
                at: polarToCartesian(centre, radius: radius, angle: angle(hour)),
                disc: radius * 0.085,
                colour: Self.sunLow.mixed(with: Self.sunHigh, daylight)
            )

            // Night, from sunset round through midnight to sunrise, with its
            // edge softened like the day dial's.
            let night = wedgePath(center: centre, radius: far, startAngle: angle(sunset), endAngle: angle(sunrise))
            context.drawLayer { layer in
                layer.addFilter(.blur(radius: radius * 0.025))
                layer.fill(night, with: .color(Self.night))
            }
            context.drawLayer { layer in
                layer.clip(to: night)
                layer.stroke(ring, with: .color(ringColour), lineWidth: 1.5)
            }

            // Once the sun is down, a small ember carries on round the ring
            // in its place, so the hour can still be read through the night.
            let h = hour.truncatingRemainder(dividingBy: 24)
            let down = h > sunset ? min(h - sunset, sunrise + 24 - h) : (h < sunrise ? min(sunrise - h, h + 24 - sunset) : 0)
            let ember = smooth(down / 0.4)
            if ember > 0 {
                let at = polarToCartesian(centre, radius: radius, angle: angle(hour))
                let r = radius * 0.026
                let glow = Path(ellipseIn: CGRect(x: at.x - r * 2.4, y: at.y - r * 2.4, width: r * 4.8, height: r * 4.8))
                context.fill(glow, with: .radialGradient(
                    Gradient(colors: [Self.sunLow.opacity(0.45 * ember), Self.sunLow.opacity(0)]),
                    center: at, startRadius: r * 0.6, endRadius: r * 2.4
                ))
                let dot = Path(ellipseIn: CGRect(x: at.x - r, y: at.y - r, width: r * 2, height: r * 2))
                context.fill(dot, with: .color(Self.sunLow.opacity(ember)))
            }
        }
    }

    // MARK: Stars

    private struct Star {
        var x: Double, y: Double, size: Double
        var points: Bool
    }

    /// Scattered by hand-like chance rather than evenly, as on the watch:
    /// a few four-pointed stars among many small round ones. Positions are
    /// fractions of the screen; sizes are fractions of the dial's radius.
    private static let stars: [Star] = {
        var state: UInt64 = 5
        func next() -> Double {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return Double(state >> 33) / Double(1 << 31)
        }
        return (0..<130).map { _ in
            let size = next()
            let points = size > 0.72
            return Star(
                x: next(), y: next(),
                size: points ? 0.022 + (size - 0.72) * 0.11 : 0.004 + size * 0.008,
                points: points
            )
        }
    }()

    /// The watch's star: four long points with shallow waists between them.
    private static func starPath(at centre: CGPoint, radius: Double) -> Path {
        var path = Path()
        for i in 0..<8 {
            let r = i % 2 == 0 ? radius : radius * 0.30
            let a = Double(i) * .pi / 4
            let point = CGPoint(x: centre.x + r * sin(a), y: centre.y - r * cos(a))
            if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }

    /// Midday at the top, midnight at the bottom. The top is the moment the
    /// sun is highest, which the clock may call 1 PM in summer.
    private func angle(_ hour: Double) -> Double {
        hourToAngle(hour + 24 - (sunrise + sunset) / 2)
    }

    private func smooth(_ x: Double) -> Double {
        let t = min(max(x, 0), 1)
        return t * t * (3 - 2 * t)
    }
}

/// How light the sky is: 0 at night, 1 in full daylight.
enum SkyLight {
    static func share(hour: Double, sunrise: Double, sunset: Double) -> Double {
        func smooth(_ x: Double) -> Double {
            let t = min(max(x, 0), 1)
            return t * t * (3 - 2 * t)
        }
        // The sky starts to lighten an hour before the sun shows, so the
        // stars have gone by sunrise.
        return min(smooth((hour - (sunrise - 1.0)) / 2.4), smooth(((sunset + 1.0) - hour) / 2.4))
    }
}

/// The moon in its phase, cut in the same manner as the sun: the lit part a
/// plain pale shape outlined in ink, the dark part hatched, with a soft halo.
struct MoonBadge: View {
    var phase: Double

    private static let ink = Color(red: 0.24, green: 0.12, blue: 0.04)
    private static let paper = Color(red: 0.97, green: 0.94, blue: 0.80)
    private static let shade = Color(red: 0.08, green: 0.12, blue: 0.28)
    private static let silver = Color(red: 0.87, green: 0.89, blue: 0.91)

    var body: some View {
        Canvas { context, size in
            let r = min(size.width, size.height) / 2 - 1
            let centre = CGPoint(x: size.width / 2, y: size.height / 2)
            let disc = Path(ellipseIn: CGRect(x: centre.x - r, y: centre.y - r, width: r * 2, height: r * 2))
            let line = StrokeStyle(lineWidth: max(1, r * 0.09), lineCap: .round, lineJoin: .round)
            let fine = StrokeStyle(lineWidth: max(0.7, r * 0.055), lineCap: .round)

            // The dark part: a shaded disc, hatched on the slant.
            context.fill(disc, with: .color(Self.shade.opacity(0.85)))
            context.drawLayer { layer in
                layer.clip(to: disc)
                var hatch = Path()
                var offset = -2 * r
                while offset < 2 * r {
                    hatch.move(to: CGPoint(x: centre.x + offset - r, y: centre.y + r))
                    hatch.addLine(to: CGPoint(x: centre.x + offset + r, y: centre.y - r))
                    offset += r * 0.26
                }
                layer.stroke(hatch, with: .color(Self.silver.opacity(0.30)), style: fine)
            }
            context.stroke(disc, with: .color(Self.silver.opacity(0.55)), style: fine)

            // The lit part.
            let lit: Path
            switch MoonRenderer.litShape(center: centre, radius: r, phase: phase) {
            case .none: return
            case .full: lit = disc
            case .partial(let path): lit = path
            }
            context.fill(lit, with: .color(Self.paper))
            context.stroke(lit, with: .color(Self.ink), style: line)
        }
        .shadow(color: Color(red: 0.85, green: 0.88, blue: 1).opacity(0.4), radius: 10)
    }
}

/// A sun in the manner of an old woodcut: a plain disc with straight rays
/// and wavy flames by turns, all outlined in dark ink.
enum WoodcutSun {
    private static let ink = Color(red: 0.24, green: 0.12, blue: 0.04)

    static func draw(in context: inout GraphicsContext, at centre: CGPoint, disc r: Double, colour: Color) {
        let line = StrokeStyle(lineWidth: max(1, r * 0.11), lineCap: .round, lineJoin: .round)
        let fine = StrokeStyle(lineWidth: max(0.8, r * 0.075), lineCap: .round, lineJoin: .round)
        func point(_ radius: Double, _ degrees: Double) -> CGPoint {
            let a = degrees * .pi / 180
            return CGPoint(x: centre.x + radius * sin(a), y: centre.y - radius * cos(a))
        }

        // Sixteen rays: straight spikes on the eight points, flames between.
        var rays = Path()
        var hatch = Path()
        for i in 0..<16 {
            let a = Double(i) * 22.5
            if i % 2 == 0 {
                rays.move(to: point(r * 1.05, a - 10))
                rays.addLine(to: point(r * 2.05, a))
                rays.addLine(to: point(r * 1.05, a + 10))
                rays.closeSubpath()
                // One side of each spike is hatched in shadow.
                hatch.move(to: point(r * 1.12, a + 1))
                hatch.addLine(to: point(r * 1.82, a + 1))
            } else {
                rays.move(to: point(r * 1.05, a - 9))
                rays.addCurve(to: point(r * 1.78, a + 3), control1: point(r * 1.35, a - 16), control2: point(r * 1.50, a + 12))
                rays.addCurve(to: point(r * 1.05, a + 9), control1: point(r * 1.62, a + 16), control2: point(r * 1.30, a - 2))
                rays.closeSubpath()
            }
        }
        context.fill(rays, with: .color(colour))
        context.stroke(rays, with: .color(ink), style: fine)
        context.stroke(hatch, with: .color(ink.opacity(0.75)), style: fine)

        let disc = Path(ellipseIn: CGRect(x: centre.x - r, y: centre.y - r, width: r * 2, height: r * 2))
        context.fill(disc, with: .color(colour))
        context.stroke(disc, with: .color(ink), style: line)
    }
}

extension Color {
    /// Blends toward another colour in sRGB.
    func mixed(with other: Color, _ t: Double) -> Color {
        let a = UIColor(self), b = UIColor(other)
        var ar: CGFloat = 0, ag: CGFloat = 0, ab: CGFloat = 0, aa: CGFloat = 0
        var br: CGFloat = 0, bg: CGFloat = 0, bb: CGFloat = 0, ba: CGFloat = 0
        a.getRed(&ar, green: &ag, blue: &ab, alpha: &aa)
        b.getRed(&br, green: &bg, blue: &bb, alpha: &ba)
        return Color(red: lerp(ar, br, t), green: lerp(ag, bg, t), blue: lerp(ab, bb, t))
    }
}

/// How far the tree has grown at a given moment.
///
/// It grows through the morning and is full at midday, when the sun is
/// highest. It stands full until sunset, draws in slowly through the evening
/// until about eleven, then folds away quickly and rests until sunrise.
enum TreeGrowth {
    /// When the slow evening ends and the tree folds away.
    static let late = 23.0
    /// How much of the tree is left at that point.
    static let evening = 0.72
    /// Hours the quick fold takes.
    static let fold = 2.0

    static func share(hour: Double, sunrise: Double, sunset: Double) -> Double {
        let smooth = { (x: Double) -> Double in
            let t = min(max(x, 0), 1)
            return t * t * (3 - 2 * t)
        }

        let midday = (sunrise + sunset) / 2
        // Wrap times before sunrise onto the end of the previous night.
        let h = hour < sunrise ? hour + 24 : hour
        let lateHour = max(sunset + 0.5, late)
        let gone = min(lateHour + fold, sunrise + 24)

        if h < midday { return smooth((h - sunrise) / max(midday - sunrise, 0.01)) }
        if h < sunset { return 1 }
        if h < lateHour { return 1 - (1 - evening) * smooth((h - sunset) / (lateHour - sunset)) }
        if h < gone { return evening * (1 - smooth((h - lateHour) / max(gone - lateHour, 0.01))) }
        return 0
    }
}

#Preview {
    ZStack {
        SkyPalette.staticDarkBlue.color.ignoresSafeArea()
        TreeScreen(hour: 15, sunTimes: Astronomy.SunTimes(sunrise: 7.2, sunset: 16.5), moonPhase: 0.3, sky: SkyPalette.staticDarkBlue)
    }
}

// MARK: - Clock card

/// A small twelve-hour clock in the woodcut manner of the sun and moon: a
/// cream face, ink ticks and two ink hands. No numerals.
private struct ClockCard: View {
    /// Decimal hours, 0 to 24.
    var hour: Double

    private static let ink = Color(red: 0.24, green: 0.12, blue: 0.04)
    private static let face = Color(red: 0.97, green: 0.94, blue: 0.80)
    private static let gold = Color(red: 1.0, green: 0.78, blue: 0.40)

    var body: some View {
        Canvas { context, size in
            let side = min(size.width, size.height)
            let card = Path(roundedRect: CGRect(origin: .zero, size: size).insetBy(dx: 1, dy: 1), cornerRadius: side * 0.2)
            context.fill(card, with: .color(Color(red: 0.07, green: 0.09, blue: 0.16).opacity(0.94)))
            context.stroke(card, with: .color(.white.opacity(0.28)), lineWidth: 1)

            let centre = CGPoint(x: size.width / 2, y: size.height / 2)
            let r = side * 0.40
            let dial = Path(ellipseIn: CGRect(x: centre.x - r, y: centre.y - r, width: r * 2, height: r * 2))
            context.fill(dial, with: .color(Self.face))
            context.stroke(dial, with: .color(Self.ink), lineWidth: max(1.5, r * 0.07))

            // Twelve ticks, the quarters longer and heavier.
            for tick in 0..<12 {
                let angle = Double(tick) * 30 - 90
                let quarter = tick % 3 == 0
                var mark = Path()
                mark.move(to: polarToCartesian(centre, radius: r * (quarter ? 0.70 : 0.78), angle: angle))
                mark.addLine(to: polarToCartesian(centre, radius: r * 0.88, angle: angle))
                context.stroke(mark, with: .color(Self.ink), style: StrokeStyle(lineWidth: r * (quarter ? 0.07 : 0.04), lineCap: .round))
            }

            func hand(turns: Double, length: Double, width: Double) {
                let angle = turns * 360 - 90
                var path = Path()
                path.move(to: polarToCartesian(centre, radius: r * -0.12, angle: angle))
                path.addLine(to: polarToCartesian(centre, radius: r * length, angle: angle))
                context.stroke(path, with: .color(Self.ink), style: StrokeStyle(lineWidth: r * width, lineCap: .round))
            }
            hand(turns: hour.truncatingRemainder(dividingBy: 12) / 12, length: 0.46, width: 0.10)
            hand(turns: (hour * 60).truncatingRemainder(dividingBy: 60) / 60, length: 0.68, width: 0.06)

            let hub = r * 0.08
            let boss = Path(ellipseIn: CGRect(x: centre.x - hub, y: centre.y - hub, width: hub * 2, height: hub * 2))
            context.fill(boss, with: .color(Self.gold))
            context.stroke(boss, with: .color(Self.ink), lineWidth: max(1, r * 0.03))
        }
        .shadow(color: .black.opacity(0.5), radius: 8, y: 3)
    }
}
