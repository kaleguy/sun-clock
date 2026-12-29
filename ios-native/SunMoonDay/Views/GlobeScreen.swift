import SceneKit
import SwiftUI

/// The third screen: the Earth from space, in NASA's satellite imagery, lit
/// by the sun as it stands right now. Day falls on the side facing the sun
/// and the city lights come up on the other. Drag to turn it, pinch to zoom.
struct GlobeScreen: View {
    var date: Date
    var city: City
    /// False while another screen is showing, so the spin can rest.
    var isActive = true

    /// How the globe is turned and how close the camera stands.
    @State private var pose = GlobePose()
    /// The pose when the current drag or pinch began.
    @State private var dragStart: GlobePose?
    @State private var pinchStart: Double?
    @State private var settled = false
    /// With the moon out, the view stands further back so there is room for
    /// it to go round the Earth.
    @AppStorage(SettingsKey.globeMoon) private var showMoon = false
    @AppStorage(SettingsKey.globeClouds) private var showClouds = true
    @AppStorage(SettingsKey.globeEquator) private var showEquator = false
    /// Turning by itself, pole upright. Dragging is off while it does.
    @AppStorage(SettingsKey.globeSpin) private var spinning = false
    /// When the spin began and how the globe stood then.
    @State private var spinFrom: SpinStart?
    @State private var showPanel = false

    private struct SpinStart {
        var date: Date
        var yaw: Double
        var pitch: Double
    }

    /// The moon's month, played through. Nil when it isn't running.
    @State private var orbit: OrbitRun?

    private struct OrbitRun: Equatable {
        /// When it began, by the wall clock.
        var began: Date
        /// The real moment in the middle of the month shown.
        var today: Date
        /// How the globe stood when it began.
        var yaw: Double
        var pitch: Double
    }

    /// Fifteen days either side of today: once round for the moon.
    private static let orbitDays = 30.0
    /// Slow enough that the Earth's turning can be followed.
    private static let orbitSecondsPerDay = 4.0
    private static var orbitDuration: Double { orbitDays * orbitSecondsPerDay }
    /// The view stands still against the sun, which shines from the front
    /// right, and looks down a little so the moon's path opens into an oval.
    private static let orbitSunAzimuth = 50.0 * Double.pi / 180
    private static let orbitPitch = 0.42

    /// How far through the month, 0 to 1.
    private func orbitProgress(at moment: Date) -> Double {
        guard let orbit else { return 0 }
        return min(max(moment.timeIntervalSince(orbit.began) / Self.orbitDuration, 0), 1)
    }

    /// The moment the scene shows: now, or the day the month has reached.
    private func shownDate(at moment: Date) -> Date {
        guard let orbit else { return date }
        return orbit.today.addingTimeInterval((orbitProgress(at: moment) - 0.5) * Self.orbitDays * 86_400)
    }

    /// The turn that keeps the sun where it is in the view on a given day.
    private static func orbitYaw(_ day: Date) -> Double {
        orbitSunAzimuth - sunPoint(day).longitude * .pi / 180
    }

    private func startOrbit(progress: Double = 0) {
        let now = Date()
        let here = pose(at: now)
        orbit = OrbitRun(
            began: now.addingTimeInterval(-progress * Self.orbitDuration),
            today: date, yaw: here.yaw, pitch: here.pitch
        )
    }

    private func stopOrbit() {
        guard orbit != nil else { return }
        let last = pose(at: Date())
        orbit = nil
        // Glide back by the short way round.
        pose.yaw = last.yaw + (pose.yaw - last.yaw).remainder(dividingBy: 2 * .pi)
        pose.zoom = 1
        pose.animated = true
    }

    /// One turn a minute, west to east as the Earth goes.
    private static let spinRate = 2 * Double.pi / 60

    /// How the globe stands at a moment: where the spin has carried it, or
    /// where it was last left.
    private func pose(at moment: Date) -> GlobePose {
        if let orbit {
            // It eases over from where the globe stood.
            let t = min(max(moment.timeIntervalSince(orbit.began), 0) / 1.4, 1)
            let ease = t * t * (3 - 2 * t)
            let gap = (Self.orbitYaw(shownDate(at: orbit.began)) - orbit.yaw).remainder(dividingBy: 2 * .pi)
            return GlobePose(
                yaw: Self.orbitYaw(shownDate(at: moment)) - (1 - ease) * gap,
                pitch: orbit.pitch + (Self.orbitPitch - orbit.pitch) * ease,
                zoom: 1,
                animated: false
            )
        }
        guard spinning, let from = spinFrom else { return pose }
        let elapsed = max(0, moment.timeIntervalSince(from.date))
        // The pole comes upright over the first second or so.
        let t = min(elapsed / 1.2, 1)
        let settle = 1 - t * t * (3 - 2 * t)
        return GlobePose(
            yaw: from.yaw + Self.spinRate * elapsed,
            pitch: from.pitch * settle,
            zoom: pose.zoom,
            animated: false
        )
    }

    private func setSpinning(_ on: Bool) {
        if on {
            spinFrom = SpinStart(date: Date(), yaw: pose.yaw, pitch: pose.pitch)
            spinning = true
        } else {
            // Leave it standing where the spin had brought it.
            pose = pose(at: Date())
            spinning = false
            spinFrom = nil
        }
    }

    /// Brings the city to the middle, in either mode.
    private func faceCity() {
        guard orbit == nil else { return }
        let facing = GlobePose.facing(city, animated: true)
        if spinning {
            spinFrom = SpinStart(date: Date(), yaw: facing.yaw, pitch: 0)
            pose.zoom = 1
        } else {
            pose = facing
        }
    }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let side = size.width
            let centre = CGPoint(x: size.width / 2, y: size.height * 0.46)

            ZStack {
                Color.black
                GlobeStars()

                // The scene fills the screen, so the moon can pass above and
                // below the Earth; touches are taken by a disc over the globe.
                TimelineView(.animation(minimumInterval: 1.0 / 60, paused: !((spinning || orbit != nil) && isActive))) { timeline in
                    let when = shownDate(at: timeline.date)
                    GlobeView(
                        pose: pose(at: timeline.date), sun: Self.sunDirection(when), city: city,
                        moon: showMoon || orbit != nil ? Self.moonPlace(when) : nil,
                        clouds: showClouds, equator: showEquator
                    )
                }
                .frame(width: size.width, height: size.height)
                .offset(y: centre.y - size.height / 2)
                .allowsHitTesting(false)

                // Touches on the globe turn it; the page is swiped from
                // above or below it. While it spins by itself the globe is
                // not for turning, and the page can be swiped anywhere.
                if !spinning && orbit == nil {
                    Color.clear
                        .frame(width: side * 0.94, height: side * 0.94)
                        .contentShape(Circle())
                        .gesture(turn(side: side))
                        .simultaneousGesture(pinch)
                        .position(centre)
                        .accessibilityElement()
                        .accessibilityLabel("The Earth, lit as it is now")
                        .accessibilityHint("Drag to turn, pinch to zoom")
                }

                // The month being played, as a line with today in the middle.
                if orbit != nil {
                    TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !isActive)) { timeline in
                        track(at: timeline.date, width: side * 0.74)
                    }
                    .position(x: centre.x, y: 176)
                    .transition(.opacity)
                }

                // The options sit at the top, clear of the globe.
                if showPanel {
                    panel
                        .position(x: centre.x, y: 92)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }

                // The city's name; tapping it brings the city back to the
                // centre of the globe.
                Button(action: faceCity) {
                    Text(city.name)
                        .font(.system(size: 15, weight: .light))
                        .foregroundStyle(.white.opacity(0.45))
                        .padding(.horizontal, 20)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Turns the globe to \(city.name)")
                .position(x: centre.x, y: centre.y + side / 2 + 34)

                // Brings the globe back round to the chosen city.
                Button(action: faceCity) {
                    Image(systemName: "scope")
                        .font(.system(size: 14, weight: .light))
                        .foregroundStyle(.white.opacity(0.4))
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Turn to \(city.name)")
                .position(x: centre.x + side * 0.43, y: centre.y + side * 0.43)

                // Opens the options.
                Button {
                    withAnimation(.easeOut(duration: 0.25)) { showPanel.toggle() }
                } label: {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 14, weight: .light))
                        .foregroundStyle(.white.opacity(showPanel ? 0.7 : 0.4))
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(showPanel ? "Hide globe options" : "Globe options")
                .position(x: centre.x - side * 0.43, y: centre.y + side * 0.43)
            }
        }
        .ignoresSafeArea()
        .onAppear {
            guard !settled else { return }
            settled = true
            pose = GlobePose.facing(city, animated: false)
            // For reviewing the far side: -globeTurn <degrees>.
            pose.yaw += UserDefaults.standard.double(forKey: "globeTurn") * .pi / 180
            showPanel = UserDefaults.standard.bool(forKey: "globePanel")
            if spinning { spinFrom = SpinStart(date: Date(), yaw: pose.yaw, pitch: pose.pitch) }
            // For reviewing the month: -globeOrbit <0 to 1>.
            if let at = UserDefaults.standard.string(forKey: "globeOrbit").flatMap(Double.init) { startOrbit(progress: at) }
        }
        .onChange(of: city.name) { faceCity() }
        .onChange(of: isActive) { if !isActive { stopOrbit() } }
        .task(id: orbit?.began) {
            // When the month has run, rest a moment and come back to now.
            guard let orbit else { return }
            let left = Self.orbitDuration - Date().timeIntervalSince(orbit.began) + 1.5
            try? await Task.sleep(for: .seconds(max(left, 0)))
            if !Task.isCancelled { withAnimation(.easeOut(duration: 0.3)) { stopOrbit() } }
        }
    }

    // MARK: - The month

    private func track(at moment: Date, width: Double) -> some View {
        let progress = orbitProgress(at: moment)
        let when = shownDate(at: moment)
        let half = Self.orbitDays / 2 * 86_400
        let today = orbit?.today ?? date
        let style = Date.FormatStyle().month(.abbreviated).day()
        let faint = Color.white.opacity(0.42)

        return ZStack(alignment: .topLeading) {
            // The day it has reached, over the marker.
            Text(when.formatted(style))
                .font(.system(size: 13, weight: .regular).monospacedDigit())
                .foregroundStyle(.white.opacity(0.85))
                .frame(width: 90)
                .offset(x: width * progress - 45, y: 0)

            Capsule().fill(.white.opacity(0.2))
                .frame(width: width, height: 1)
                .offset(y: 34)
            Capsule().fill(.white.opacity(0.55))
                .frame(width: max(width * progress, 0.5), height: 1)
                .offset(y: 34)
            // Today, in the middle.
            Rectangle().fill(.white.opacity(0.5))
                .frame(width: 1, height: 9)
                .offset(x: width / 2, y: 30)

            // The marker is the moon, in the phase of that day.
            MoonBadge(phase: Astronomy.moonPhase(when))
                .frame(width: 18, height: 18)
                .offset(x: width * progress - 9, y: 25)

            HStack {
                Text(today.addingTimeInterval(-half).formatted(style))
                Spacer()
                Text(today.addingTimeInterval(half).formatted(style))
            }
            .font(.system(size: 11, weight: .light))
            .foregroundStyle(faint)
            .frame(width: width)
            .offset(y: 48)
            Text("Today")
                .font(.system(size: 11, weight: .light))
                .foregroundStyle(faint)
                .frame(width: width)
                .offset(y: 48)
        }
        .frame(width: width, height: 64, alignment: .topLeading)
        .accessibilityElement()
        .accessibilityLabel("The moon's month")
        .accessibilityValue(when.formatted(style))
    }

    // MARK: - Options

    /// Five switches in a row: clouds, the moon, the equator, the spin, and
    /// the moon's month played through.
    private var panel: some View {
        HStack(spacing: 2) {
            chip("Clouds", symbol: showClouds ? "cloud.fill" : "cloud", on: showClouds) {
                showClouds.toggle()
            }
            chip("Moon", symbol: showMoon ? "moon.fill" : "moon", on: showMoon) {
                showMoon.toggle()
                pose.zoom = 1
                if !spinning { pose.animated = true }
            }
            chip("Equator", symbol: "circle.and.line.horizontal", on: showEquator) {
                showEquator.toggle()
            }
            chip("Spin", symbol: "arrow.triangle.2.circlepath", on: spinning) {
                setSpinning(!spinning)
            }
            chip("Orbit", symbol: orbit != nil ? "stop.circle" : "play.circle", on: orbit != nil) {
                withAnimation(.easeOut(duration: 0.3)) {
                    if orbit != nil { stopOrbit() } else { startOrbit() }
                }
            }
        }
        .padding(6)
        .background(RoundedRectangle(cornerRadius: 20).fill(Color(red: 0.07, green: 0.09, blue: 0.16).opacity(0.9)))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(.white.opacity(0.16), lineWidth: 1))
    }

    private func chip(_ title: String, symbol: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.system(size: 15, weight: .regular))
                    .frame(height: 18)
                Text(title)
                    .font(.system(size: 11, weight: on ? .medium : .light))
                    .lineLimit(1)
                    .fixedSize()
            }
            .foregroundStyle(.white.opacity(on ? 0.92 : 0.5))
            .frame(width: 60, height: 50)
            .background(RoundedRectangle(cornerRadius: 14).fill(.white.opacity(on ? 0.16 : 0)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue(on ? "On" : "Off")
        .accessibilityAddTraits(.isButton)
    }

    private func turn(side: Double) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let start = dragStart ?? pose
                dragStart = start
                // A drag across the globe's width turns it about a third of
                // the way round; less when zoomed in, so it tracks the finger.
                let perPoint = 2.2 / side / start.zoom
                pose = GlobePose(
                    yaw: start.yaw + value.translation.width * perPoint,
                    pitch: GlobePose.clampPitch(start.pitch + value.translation.height * perPoint),
                    zoom: start.zoom,
                    animated: false
                )
            }
            .onEnded { value in
                let start = dragStart ?? pose
                dragStart = nil
                // Let go while moving and it glides on a little.
                let perPoint = 2.2 / side / start.zoom
                let extra = CGSize(
                    width: value.predictedEndTranslation.width - value.translation.width,
                    height: value.predictedEndTranslation.height - value.translation.height
                )
                pose = GlobePose(
                    yaw: pose.yaw + extra.width * perPoint * 0.6,
                    pitch: GlobePose.clampPitch(pose.pitch + extra.height * perPoint * 0.6),
                    zoom: pose.zoom,
                    animated: true
                )
            }
    }

    private var pinch: some Gesture {
        MagnificationGesture()
            .onChanged { scale in
                let start = pinchStart ?? pose.zoom
                pinchStart = start
                pose.zoom = min(max(start * scale, 0.8), 2.6)
                pose.animated = false
            }
            .onEnded { _ in pinchStart = nil }
    }

    /// The direction of the sun from the Earth's centre, in the globe's own
    /// frame: the point on the ground with the sun straight overhead.
    static func sunDirection(_ date: Date) -> SCNVector3 {
        let spot = sunPoint(date)
        return GlobePose.point(latitude: spot.latitude, longitude: spot.longitude)
    }

    /// The place on Earth with the sun overhead, in degrees.
    static func sunPoint(_ date: Date) -> (latitude: Double, longitude: Double) {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0)!
        let day = Double(utc.ordinality(of: .day, in: .year, for: date) ?? 1)
        let parts = utc.dateComponents([.hour, .minute, .second], from: date)
        let hours = Double(parts.hour ?? 0) + Double(parts.minute ?? 0) / 60 + Double(parts.second ?? 0) / 3600

        let latitude = 23.45 * sin(2 * .pi / 365 * (day - 81))
        let b = 2 * Double.pi * (day - 81) / 364
        let equationOfTime = 9.87 * sin(2 * b) - 7.53 * cos(b) - 1.5 * sin(b)
        let longitude = -15 * (hours + equationOfTime / 60 - 12)
        return (latitude, longitude)
    }

    /// Where the moon stands over the Earth, and which way its own north
    /// pole points, both in the globe's frame.
    static func moonPlace(_ date: Date) -> MoonPlace {
        let spot = Astronomy.moonSubpoint(date)
        // The moon's axis is nearly square to the plane of the planets, so
        // its north is the pole of that plane, which wheels round the
        // Earth's own pole once a day as the Earth turns.
        let north = GlobePose.point(latitude: 66.56, longitude: 270 - spot.siderealDegrees)
        return MoonPlace(
            direction: GlobePose.point(latitude: spot.latitude, longitude: spot.longitude),
            north: north
        )
    }
}

struct MoonPlace: Equatable {
    var direction: SCNVector3
    var north: SCNVector3

    static func == (a: MoonPlace, b: MoonPlace) -> Bool {
        a.direction.x == b.direction.x && a.direction.y == b.direction.y && a.direction.z == b.direction.z
            && a.north.x == b.north.x && a.north.y == b.north.y && a.north.z == b.north.z
    }
}

/// How the globe is turned towards the viewer.
struct GlobePose: Equatable {
    /// Radians about the polar axis, and tipping the pole towards the viewer.
    var yaw = 0.0
    var pitch = 0.0
    /// 1 shows the whole globe; larger is closer.
    var zoom = 1.0
    /// Whether to glide to this pose or jump to it.
    var animated = false

    static func clampPitch(_ pitch: Double) -> Double {
        min(max(pitch, -1.48), 1.48)
    }

    /// The pose with a city at the centre of the view.
    static func facing(_ city: City, animated: Bool) -> GlobePose {
        GlobePose(
            yaw: -city.longitude * .pi / 180,
            pitch: clampPitch(city.latitude * .pi / 180),
            zoom: 1,
            animated: animated
        )
    }

    /// A place on the unit globe. Greenwich on the equator faces +z, east is
    /// towards +x and the north pole is +y.
    static func point(latitude: Double, longitude: Double, radius: Double = 1) -> SCNVector3 {
        let phi = latitude * .pi / 180, lambda = longitude * .pi / 180
        return SCNVector3(
            Float(radius * cos(phi) * sin(lambda)),
            Float(radius * sin(phi)),
            Float(radius * cos(phi) * cos(lambda))
        )
    }
}

// MARK: - The scene

private struct GlobeView: UIViewRepresentable {
    var pose: GlobePose
    var sun: SCNVector3
    var city: City
    /// Nil hides the moon and brings the view in close.
    var moon: MoonPlace?
    var clouds = true
    var equator = false

    final class Coordinator {
        /// Tips the pole towards or away from the viewer, about the screen's
        /// own horizontal axis.
        let tilt = SCNNode()
        /// Spins the globe about its polar axis, inside the tilt.
        let spin = SCNNode()
        let camera = SCNNode()
        let marker = SCNNode()
        let moon = SCNNode()
        let clouds = SCNNode()
        let equator = SCNNode()
        var moonMaterial: SCNMaterial?
        var moonShown: Bool?
        var lastDistance: Double?
        var materials: [SCNMaterial] = []
        var lastPose: GlobePose?
        var lastCity: String?
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        view.backgroundColor = .clear
        view.isOpaque = false
        view.antialiasingMode = .multisampling4X
        view.isUserInteractionEnabled = false
        view.rendersContinuously = false

        let scene = SCNScene()
        scene.background.contents = UIColor.clear
        let parts = context.coordinator

        // The Earth. Its lighting is worked out in the shader from the sun's
        // direction, so no lamp is needed in the scene.
        let sphere = SCNSphere(radius: 1)
        sphere.segmentCount = 96
        let surface = SCNMaterial()
        surface.lightingModel = .constant
        surface.diffuse.contents = UIImage(named: "EarthDay")
        surface.emission.contents = UIImage(named: "EarthNight")
        for property in [surface.diffuse, surface.emission] {
            property.mipFilter = .linear
            property.maxAnisotropy = 8
        }
        surface.shaderModifiers = [.surface: Self.earthShader]
        sphere.materials = [surface]
        let earth = SCNNode(geometry: sphere)
        // SceneKit wraps the map with Greenwich facing +z, which is what
        // GlobePose.point assumes; this is here in case a map ever differs.
        earth.eulerAngles.y = Self.mapTurn
        parts.spin.addChildNode(earth)

        // Clouds, a little above the ground. The map is NASA's Blue Marble
        // cloud cover, as a mask: white where there is cloud.
        let layer = SCNSphere(radius: 1.008)
        layer.segmentCount = 96
        let vapour = SCNMaterial()
        vapour.lightingModel = .constant
        vapour.diffuse.contents = UIImage(named: "EarthClouds")
        vapour.diffuse.mipFilter = .linear
        vapour.blendMode = .alpha
        vapour.writesToDepthBuffer = false
        vapour.shaderModifiers = [.fragment: Self.cloudShader]
        layer.materials = [vapour]
        parts.clouds.geometry = layer
        parts.clouds.eulerAngles.y = Self.mapTurn
        parts.clouds.renderingOrder = 1
        parts.spin.addChildNode(parts.clouds)

        // The equator, a fine pale line just above the clouds.
        let hoop = SCNTorus(ringRadius: 1.011, pipeRadius: 0.0028)
        hoop.ringSegmentCount = 180
        hoop.pipeSegmentCount = 8
        let thread = SCNMaterial()
        thread.lightingModel = .constant
        thread.diffuse.contents = UIColor(red: 1, green: 0.90, blue: 0.66, alpha: 1)
        hoop.materials = [thread]
        parts.equator.geometry = hoop
        parts.equator.opacity = 0.75
        parts.equator.renderingOrder = 2
        parts.equator.isHidden = true
        parts.spin.addChildNode(parts.equator)

        // A thin shell of air, seen as a blue glow round the lit limb.
        let shell = SCNSphere(radius: Self.airRadius)
        shell.segmentCount = 96
        let air = SCNMaterial()
        air.lightingModel = .constant
        air.diffuse.contents = UIColor.black
        air.cullMode = .front
        air.blendMode = .add
        air.writesToDepthBuffer = false
        air.shaderModifiers = [.fragment: Self.airShader]
        shell.materials = [air]
        let sky = SCNNode(geometry: shell)
        sky.renderingOrder = 3
        parts.spin.addChildNode(sky)

        // The chosen city.
        let dot = SCNSphere(radius: 0.011)
        let glow = SCNMaterial()
        glow.lightingModel = .constant
        glow.diffuse.contents = UIColor(red: 1, green: 0.86, blue: 0.55, alpha: 1)
        dot.materials = [glow]
        parts.marker.geometry = dot
        parts.spin.addChildNode(parts.marker)

        // The moon, in LRO's map of its surface. It goes in with the Earth,
        // so turning the globe carries it round as well.
        let ball = SCNSphere(radius: Self.moonRadius)
        ball.segmentCount = 64
        let regolith = SCNMaterial()
        regolith.lightingModel = .constant
        regolith.diffuse.contents = UIImage(named: "MoonSurface")
        regolith.diffuse.mipFilter = .linear
        regolith.shaderModifiers = [.surface: Self.moonShader]
        ball.materials = [regolith]
        parts.moon.geometry = ball
        parts.moon.isHidden = true
        parts.moonMaterial = regolith
        parts.spin.addChildNode(parts.moon)

        // Two nodes, so the spin always happens first and the tilt is always
        // about the screen's horizontal: north stays at the top.
        parts.tilt.addChildNode(parts.spin)
        scene.rootNode.addChildNode(parts.tilt)
        parts.materials = [surface, air, vapour]

        let camera = SCNCamera()
        camera.projectionDirection = .horizontal
        camera.fieldOfView = 30
        camera.zNear = 0.1
        camera.zFar = 20
        parts.camera.camera = camera
        scene.rootNode.addChildNode(parts.camera)

        view.scene = scene
        view.pointOfView = parts.camera
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        let parts = context.coordinator

        for material in parts.materials {
            material.setValue(NSValue(scnVector3: sun), forKey: "sunDir")
        }

        if parts.lastCity != city.name {
            parts.lastCity = city.name
            parts.marker.position = GlobePose.point(latitude: city.latitude, longitude: city.longitude, radius: 1.012)
        }

        parts.clouds.isHidden = !clouds
        parts.equator.isHidden = !equator

        if let moon {
            // The near side faces the Earth, with the moon's north up.
            let towardsEarth = -simd_normalize(simd_float3(moon.direction))
            let side = simd_normalize(simd_cross(simd_float3(moon.north), towardsEarth))
            let up = simd_cross(towardsEarth, side)
            let turn = simd_float3x3(columns: (side, up, towardsEarth))
            let at = -towardsEarth * Self.moonDistance
            parts.moon.simdTransform = simd_float4x4(
                simd_float4(side, 0), simd_float4(up, 0), simd_float4(towardsEarth, 0), simd_float4(at, 1)
            )
            // The shader wants the sun's direction in the moon's own frame.
            let local = turn.transpose * simd_float3(sun)
            parts.moonMaterial?.setValue(NSValue(scnVector3: SCNVector3(local)), forKey: "sunDir")
        }

        let moonShown = moon != nil
        let moonChanged = parts.moonShown != nil && parts.moonShown != moonShown
        guard parts.lastPose != pose || parts.moonShown != moonShown else { return }
        let first = parts.lastPose == nil
        parts.lastPose = pose
        parts.moonShown = moonShown
        if moonShown { parts.moon.isHidden = false }

        // The turning follows the pose frame by frame, or glides to it.
        SCNTransaction.begin()
        SCNTransaction.animationDuration = pose.animated && !first ? 0.9 : 0
        SCNTransaction.animationTimingFunction = CAMediaTimingFunction(name: .easeOut)
        parts.spin.eulerAngles = SCNVector3(0, Float(pose.yaw), 0)
        parts.tilt.eulerAngles = SCNVector3(Float(pose.pitch), 0, 0)
        SCNTransaction.commit()

        // The camera moves only when its distance changes, so a glide in
        // or out is left to finish while the globe turns. At zoom 1 the
        // globe spans about 86% of the view's width; with the moon out,
        // the whole of its path does.
        let distance = (moonShown ? Self.moonView : Self.earthView) / pose.zoom
        if parts.lastDistance != distance {
            parts.lastDistance = distance
            SCNTransaction.begin()
            SCNTransaction.animationDuration = (pose.animated || moonChanged) && !first ? 0.9 : 0
            SCNTransaction.animationTimingFunction = CAMediaTimingFunction(name: .easeOut)
            SCNTransaction.completionBlock = { [weak parts] in
                if let parts, parts.moonShown == false { parts.moon.isHidden = true }
            }
            parts.camera.position = SCNVector3(0, 0, Float(distance))
            SCNTransaction.commit()
        } else if !moonShown {
            parts.moon.isHidden = true
        }
    }

    private static let earthView = 4.45
    private static let moonView = 9.6
    /// In Earth radii. The moon is its true size, but stands some thirty
    /// times closer than the real one so that both fit on a screen.
    private static let moonRadius: CGFloat = 0.2727
    private static let moonDistance: Float = 2.15

    private static let mapTurn: Float = 0
    private static let airRadius: CGFloat = 1.10

    /// Day where the sun is up, the lights of the cities where it is down,
    /// a soft band of dusk between, and a blue rim of air at the edge.
    private static let earthShader = """
    #pragma arguments
    float3 sunDir;
    #pragma body
    float3 toSun = normalize((scn_node.modelViewTransform * float4(sunDir, 0.0)).xyz);
    float3 n = normalize(_surface.normal);
    float facing = dot(n, toSun);
    float day = smoothstep(-0.10, 0.16, facing);
    float lit = 0.30 + 0.70 * pow(clamp(facing, 0.0, 1.0), 0.55);
    float3 dayColor = _surface.diffuse.rgb * lit;
    float3 nightColor = _surface.emission.rgb * 1.7;
    float3 colour = mix(nightColor, dayColor, day);
    // Dusk: a warm cast just on the day side of the line.
    float dusk = smoothstep(-0.10, 0.06, facing) * (1.0 - smoothstep(0.06, 0.30, facing));
    colour *= mix(float3(1.0), float3(1.18, 0.86, 0.66), dusk * 0.55);
    float rim = pow(1.0 - clamp(dot(n, normalize(_surface.view)), 0.0, 1.0), 3.0);
    colour += float3(0.30, 0.52, 1.0) * rim * (0.10 + 0.90 * day) * 0.7;
    _surface.diffuse = float4(colour, 1.0);
    _surface.emission = float4(0.0, 0.0, 0.0, 1.0);
    """

    /// Sunlit grey with a crisp edge to the shadow, and a trace of light on
    /// the dark side so the whole disc can be made out.
    private static let moonShader = """
    #pragma arguments
    float3 sunDir;
    #pragma body
    float3 toSun = normalize((scn_node.modelViewTransform * float4(sunDir, 0.0)).xyz);
    float facing = dot(normalize(_surface.normal), toSun);
    float day = smoothstep(-0.02, 0.07, facing);
    float lit = 0.35 + 0.65 * pow(clamp(facing, 0.0, 1.0), 0.6);
    float3 colour = _surface.diffuse.rgb * (lit * day * 1.25 + 0.035);
    _surface.diffuse = float4(colour, 1.0);
    """

    /// White in sunlight, warm at dusk, and all but gone at night, when
    /// the city lights show through.
    private static let cloudShader = """
    #pragma arguments
    float3 sunDir;
    #pragma transparent
    #pragma body
    float3 toSun = normalize((scn_node.modelViewTransform * float4(sunDir, 0.0)).xyz);
    float facing = dot(normalize(_surface.normal), toSun);
    float day = smoothstep(-0.12, 0.18, facing);
    float lit = 0.35 + 0.65 * pow(clamp(facing, 0.0, 1.0), 0.55);
    float dusk = smoothstep(-0.10, 0.06, facing) * (1.0 - smoothstep(0.06, 0.30, facing));
    float3 tint = mix(float3(1.0), float3(1.15, 0.82, 0.62), dusk * 0.6);
    float cover = _surface.diffuse.r;
    float alpha = cover * 0.92 * day;
    _output.color = float4(tint * lit * alpha, alpha);
    """

    private static let airShader = """
    #pragma arguments
    float3 sunDir;
    #pragma transparent
    #pragma body
    float3 toSun = normalize((scn_node.modelViewTransform * float4(sunDir, 0.0)).xyz);
    float3 centre = (scn_node.modelViewTransform * float4(0.0, 0.0, 0.0, 1.0)).xyz;
    float3 away = _surface.position - centre;
    // Which way round the limb this bit of air lies, as seen from here.
    float3 limb = normalize(float3(away.xy, 0.0001));
    float edge = abs(dot(normalize(_surface.normal), normalize(_surface.view)));
    // Brightest against the Earth's limb, gone at the shell's own edge.
    float glow = pow(clamp(edge / 0.4166, 0.0, 1.0), 4.0);
    // Lit on the sunward side of the limb, and fainter all round when the
    // sun is behind the Earth and the night side is in view.
    float day = smoothstep(-0.5, 0.3, dot(limb, toSun));
    float front = mix(0.30, 1.0, smoothstep(-0.6, 0.4, toSun.z));
    float strength = glow * (0.04 + 0.96 * day) * front * 0.5;
    _output.color = float4(float3(0.35, 0.60, 1.0) * strength, strength);
    """
}

// MARK: - Stars behind the globe

private struct GlobeStars: View {
    var body: some View {
        Canvas { context, size in
            var rng = Mulberry32(seed: 23)
            for _ in 0..<170 {
                let at = CGPoint(x: rng.next() * size.width, y: rng.next() * size.height)
                let roll = rng.next()
                let r = roll < 0.08 ? 1.1 : (roll < 0.3 ? 0.7 : 0.45)
                let opacity = roll < 0.08 ? 0.8 : (roll < 0.3 ? 0.45 : 0.25)
                context.fill(
                    Path(ellipseIn: CGRect(x: at.x - r, y: at.y - r, width: r * 2, height: r * 2)),
                    with: .color(Color(red: 220 / 255, green: 225 / 255, blue: 1, opacity: opacity))
                )
            }
        }
        .accessibilityHidden(true)
    }
}
