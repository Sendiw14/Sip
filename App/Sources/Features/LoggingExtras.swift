import AVFoundation
import CoreMotion
import FoundationModels
import SipCore
import SwiftUI
import Vision

// MARK: - 25 / 25b Tilt to pour

/// Tip the phone like a jug: pour rate grows with tilt past 25°. Levelling the phone stops the pour.
/// Without motion hardware (Simulator, or Reduce Motion) a slider stands in.
struct TiltPourView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    // Gallery S0303 holds the drawn tilt state: 620 ml poured with the phone tipped (the Simulator has no motion).
    @State private var poured = Gallery.pourStill ? 620.0 : 0
    @State private var tilt = Gallery.pourStill ? 40.0 : 0
    @State private var motion = CMMotionManager()

    private var pouring: Bool { tilt > 25 }
    @Environment(\.dynamicTypeSize) private var typeSize
    private var hasMotion: Bool { Gallery.pourStill || (motion.isDeviceMotionAvailable && !reduceMotion) }

    @State private var world = ReefWorld.fromLaunchArguments()

    private func number(_ ml: Int) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(Units.number(ml, model.unit)).sipText(.heroNumber).monospacedDigit().lineLimit(1).minimumScaleFactor(0.4)
                .contentTransition(.numericText(value: Double(ml)))
            Text(Units.suffix(model.unit)).sipText(.heroUnit).lineLimit(1)
        }
        .foregroundStyle(SipColor.ink)
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(.spring(duration: 0.5, bounce: 0.15), value: ml)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Poured \(Units.spoken(ml, model.unit))")
    }

    /// The water stands a quarter up with nothing poured and rises with the pour (S0303).
    private func level(_ ml: Int) -> Double { 0.25 + 0.4 * min(Double(ml) / 1_000, 1) }

    var body: some View {
        let ml = Int(poured.rounded())
        GeometryReader { proxy in
            let surface = SceneView.layout(proxy.size).waterline(progress: level(ml))
            ZStack(alignment: .topLeading) {
                SceneView(camera: .surface, progress: level(ml), lighting: .day, corals: 0)
                    .animation(.spring(duration: 0.5, bounce: 0.15), value: ml)
                    .accessibilityHidden(true)
                if pouring {
                    // The stream curves in from the top right edge and rings the surface where it lands (S0303).
                    let land = CGPoint(x: proxy.size.width - 60, y: surface)
                    Path { p in
                        p.move(to: CGPoint(x: proxy.size.width - 30, y: 0))
                        p.addQuadCurve(to: land, control: CGPoint(x: proxy.size.width - 58, y: surface * 0.3))
                    }
                    .stroke(LinearGradient(colors: [.white.opacity(0.9), Color(hex: 0x8FD3FF).opacity(0.85)], startPoint: .top, endPoint: .bottom),
                            style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    .accessibilityHidden(true)
                    Ellipse().stroke(.white.opacity(0.85), lineWidth: 1.5)
                        .frame(width: 60, height: 14)
                        .position(land)
                        .accessibilityHidden(true)
                }
                // The number rides the surface.
                if !typeSize.isAccessibilitySize {
                    number(ml).padding(.horizontal, SipSpace.floatingMargin).offset(y: surface - 120)
                }
            }
            .environment(world)
        }
        // Measured full screen, like the scene, so the number sits on the drawn surface.
        .ignoresSafeArea()
        .safeAreaInset(edge: .top, alignment: .leading) {
            VStack(alignment: .leading, spacing: SipSpace.s) {
                RoundGlassButton(symbol: "xmark", label: "Close", recipe: .light) { dismiss() }
                    .padding(.bottom, SipSpace.s)
                VStack(alignment: .leading, spacing: SipSpace.s) {
                    Text("TILT YOUR PHONE").sipText(.goalLabel).foregroundStyle(SipColor.textOnSky)
                    Text("Pour it in").sipText(.largeTitle).foregroundStyle(SipColor.ink).accessibilityAddTraits(.isHeader)
                    // At accessibility sizes the number stands here, and the line by the buttons says what to do.
                    if typeSize.isAccessibilitySize {
                        number(ml)
                    } else {
                        Text(hasMotion ? "Tip the phone like a glass. The water follows." : "Drag to set how much you poured.")
                            .sipText(.body).foregroundStyle(SipColor.textOnSky)
                    }
                }
                .skyTextGround()
            }
            .padding(.horizontal, SipSpace.floatingMargin)
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: SipSpace.m) {
                if hasMotion {
                    Text(pouring ? "Pouring… level your phone to stop" : (ml > 0 ? "Tip again to pour more" : "Tip to start pouring"))
                        .sipText(.footnote).foregroundStyle(.white)
                        .accessibilityIdentifier(pouring ? "screen.25b" : "screen.25")
                } else {
                    Slider(value: $poured, in: 0...1_000, step: 10) { Text("Amount") }
                        .tint(.white)
                        .accessibilityValue(Units.spoken(ml, model.unit))
                    Text("Motion is not available here, so the slider sets the amount.")
                        .sipText(.footnote).foregroundStyle(.white)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Button("Log \(model.fmt(ml))") {
                    model.log(.water, volumeML: ml, source: .tilt)
                    dismiss()
                }
                .buttonStyle(.sipOnScene)
                .disabled(ml < 10)
                if ml > 0 {
                    Button { poured = 0 } label: {
                        Text("Start over").sipText(.button).foregroundStyle(.white).frame(maxWidth: .infinity, minHeight: 44)
                    }
                }
            }
            .padding(.horizontal, SipSpace.floatingMargin)
            .padding(.bottom, SipSpace.s)
            .onboardingScrim()
        }
        .sensoryFeedback(.selection, trigger: Int(poured / 50))
        .onAppear(perform: start)
        .onDisappear { motion.stopDeviceMotionUpdates() }
        .accessibilityIdentifier("screen.25")
    }

    private func start() {
        guard hasMotion, !Gallery.pourStill else { return }
        motion.deviceMotionUpdateInterval = 1 / 30
        motion.startDeviceMotionUpdates(to: .main) { data, _ in
            guard let data else { return }
            // Roll toward either side tips the jug; pitch is ignored so holding the phone upright reads as level.
            let degrees = abs(data.attitude.roll) * 180 / .pi
            MainActor.assumeIsolated {
                tilt = degrees
                if degrees > 25 { poured = min(poured + (degrees - 25) * 0.18, 2_000) }
            }
        }
    }
}

// MARK: - Camera plumbing

/// One capture session that hands frames to a Vision handler. Camera only; nothing is stored or uploaded.
final class CameraFeed: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "sip.camera")
    private var lastRun = Date.distantPast
    var onFrame: (@Sendable (CVPixelBuffer) -> Void)?

    static var isAvailable: Bool { AVCaptureDevice.default(for: .video) != nil }

    func start() async -> Bool {
        guard await AVCaptureDevice.requestAccess(for: .video), let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device) else { return false }
        let output = AVCaptureVideoDataOutput()
        output.setSampleBufferDelegate(self, queue: queue)
        session.beginConfiguration()
        session.sessionPreset = .high
        if session.canAddInput(input) { session.addInput(input) }
        if session.canAddOutput(output) { session.addOutput(output) }
        session.commitConfiguration()
        queue.async { self.session.startRunning() }
        return true
    }

    func stop() { queue.async { self.session.stopRunning() } }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        // Two classifications a second is enough and keeps the phone cool.
        guard Date().timeIntervalSince(lastRun) > 0.5, let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        lastRun = Date()
        onFrame?(buffer)
    }
}

struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession
    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.preview.session = session
        view.preview.videoGravity = .resizeAspectFill
        return view
    }
    func updateUIView(_ uiView: PreviewView, context: Context) {}

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var preview: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }
}

// MARK: - Capture screens (S0304, S0305)

/// A full-screen dark viewfinder with a guide drawn over it and a white result panel below. The guide only helps the
/// person line things up; nothing here says the drawing was recognised.
private struct CaptureScreen<Guide: View, Panel: View>: View {
    let title: String
    /// Nil while there is no camera feed.
    let session: AVCaptureSession?
    let notice: String?
    @ViewBuilder let guide: Guide
    @ViewBuilder let panel: Panel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var panelHeight: CGFloat = 284

    var body: some View {
        NavigationStack {
            GeometryReader { geo in
                VStack(spacing: 0) {
                    if let notice, !typeSize.isAccessibilitySize {
                        Text(notice).sipText(.footnote).foregroundStyle(.white).multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, SipSpace.xl).padding(.top, SipSpace.s)
                    }
                    guide.frame(maxWidth: .infinity, maxHeight: .infinity)
                    // As tall as its content; larger text scrolls inside it, so the guide always keeps some room.
                    ScrollView {
                        VStack(alignment: .leading, spacing: SipSpace.m) {
                            // Large text reads the notice here, so the guide keeps its room.
                            if let notice, typeSize.isAccessibilitySize {
                                Text(notice).sipText(.footnote).foregroundStyle(SipColor.textPrimary)
                            }
                            panel
                        }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, SipSpace.margin).padding(.top, 22).padding(.bottom, SipSpace.xs)
                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { panelHeight = $0 }
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .frame(height: min(panelHeight, geo.size.height * (typeSize.isAccessibilitySize ? 0.5 : 0.6)))
                    .clipShape(.rect(topLeadingRadius: 36, topTrailingRadius: 36))
                    .background { SipColor.surface.clipShape(.rect(topLeadingRadius: 36, topTrailingRadius: 36)).ignoresSafeArea() }
                }
            }
            .background {
                Group {
                    if let session {
                        // The title, the close button and the notice stay readable over a bright picture.
                        CameraPreview(session: session)
                            .overlay(alignment: .top) {
                                LinearGradient(stops: [.init(color: .black.opacity(0.7), location: 0.75), .init(color: .clear, location: 1)],
                                               startPoint: .top, endPoint: .bottom).frame(height: 230)
                            }
                    } else {
                        LinearGradient(colors: [Color(hex: 0x27314E), Color(hex: 0x11182A)], startPoint: .top, endPoint: .bottom)
                    }
                }
                .ignoresSafeArea()
                .accessibilityHidden(true)
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    // Plain, so the toolbar does not shrink the 44 pt circle.
                    RoundGlassButton(symbol: "xmark", label: "Close") { dismiss() }.buttonStyle(.plain)
                }
                .sharedBackgroundVisibility(.hidden)
            }
        }
    }
}

/// The small caps label over a result.
private struct PanelEyebrow: View {
    let text: String
    var body: some View {
        Text(text).sipText(.goalLabel).foregroundStyle(SipColor.textSecondary)
    }
}

/// A menu's label in the panel: icon, name and the up-down mark (S0305).
private struct PanelMenuLabel: View {
    let title: String
    let symbol: String
    var body: some View {
        HStack(spacing: SipSpace.s) {
            Image(systemName: symbol)
            Text(title).multilineTextAlignment(.leading)
            Image(systemName: "chevron.up.chevron.down").imageScale(.small)
        }
        .sipText(.button).foregroundStyle(SipColor.link)
        .minTapTarget()
    }
}

/// White capsule with ink text, readable over any picture.
private struct GuideChip: View {
    let text: String
    var symbol: String?
    var body: some View {
        HStack(spacing: 6) {
            if let symbol { Image(systemName: symbol).foregroundStyle(SipColor.action) }
            Text(text).foregroundStyle(SipColor.ink).fixedSize(horizontal: false, vertical: true)
        }
        .sipText(.tag)
        .padding(.horizontal, SipSpace.m).padding(.vertical, 6)
        .background(.white, in: .rect(cornerRadius: 16))
    }
}

// MARK: - 26 Scan a bottle

/// Line up the water line on your bottle; Sip compares it with the last scan of the same bottle.
/// The person sets the line: automatic level detection is not attempted, so the number is never a guess.
struct BottleScanView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var feed = CameraFeed()
    @State private var cameraOn = false
    @State private var level = 0.58
    @State private var bottleID: UUID?
    @State private var addingBottle = false
    @Environment(\.dynamicTypeSize) private var typeSize

    private var bottles: [BottleProfile] {
        model.profile.bottles.isEmpty ? [BottleProfile(id: UUID(uuidString: "00000000-0000-0000-0000-00000000b750")!, name: "Your 750 ml bottle", capacityML: 750)]
                                      : model.profile.bottles
    }

    var body: some View {
        let bottle = bottles.first { $0.id == bottleID } ?? bottles[0]
        let last = BottleMemory.last(for: bottle.id)
        let leftML = Int((level * Double(bottle.capacityML)).rounded())
        let drunk = max(0, Int(((last?.level ?? 1) - level) * Double(bottle.capacityML)))
        CaptureScreen(title: "Scan bottle", session: cameraOn ? feed.session : nil,
                      notice: cameraOn ? "Fit your bottle to the outline, then drag the line to its water level."
                                       : "Camera is not available here. Drag the line to match your bottle.") {
            GeometryReader { geo in
                let height = min(geo.size.height - SipSpace.xl, 400)
                let bottleFrame = CGRect(x: (geo.size.width - height * BottleOutline.aspect) / 2, y: (geo.size.height - height) / 2,
                                         width: height * BottleOutline.aspect, height: height)
                BottleGuide(level: level, bottle: bottleFrame, overCamera: cameraOn)
                    .contentShape(.rect)
                    .gesture(DragGesture(minimumDistance: 0).onChanged { v in
                        level = min(max((bottleFrame.maxY - v.location.y) / bottleFrame.height, 0), 1)
                    })
                    .accessibilityElement()
                    .accessibilityLabel("Water line")
                    .accessibilityValue("\(Int(level * 100)) percent full")
                    .accessibilityAdjustableAction { d in level = min(max(level + (d == .increment ? 0.05 : -0.05), 0), 1) }
            }
        } panel: {
            VStack(alignment: .leading, spacing: 0) {
                // The bottle is the one the person chose, so the pack's RECOGNISED is not used.
                PanelEyebrow(text: "YOUR BOTTLE")
                Menu {
                    ForEach(bottles) { b in Button(b.name) { bottleID = b.id } }
                    Button("Add a bottle…") { addingBottle = true }
                } label: {
                    PanelMenuLabel(title: bottle.name, symbol: "waterbottle.fill")
                }
                (typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: SipSpace.m)) : AnyLayout(HStackLayout(spacing: SipSpace.m))) {
                    StatTile(title: "Left in bottle", value: model.fmt(leftML))
                    StatTile(title: last.map { "Drunk since \($0.date.formatted(date: .omitted, time: .shortened))" } ?? "Drunk from full",
                             value: model.fmt(drunk))
                }
                .padding(.top, SipSpace.xs)
                Button("Log \(model.fmt(drunk))") {
                    model.log(.water, volumeML: drunk, source: .scan)
                    BottleMemory.save(level: level, for: bottle.id)
                    dismiss()
                }
                .buttonStyle(.sipPrimary)
                .disabled(drunk < 10)
                .padding(.top, SipSpace.m)
                Button { BottleMemory.save(level: level, for: bottle.id); dismiss() } label: {
                    Text("Save level without logging").sipText(.rowTitleSmall).foregroundStyle(SipColor.link)
                        .frame(maxWidth: .infinity).minTapTarget()
                }
                Text("Measured on your iPhone. Photos never leave it.").sipText(.caption).foregroundStyle(SipColor.textSecondary)
                    .multilineTextAlignment(.center).frame(maxWidth: .infinity)
            }
        }
        .alert("Bottle size", isPresented: $addingBottle) {
            ForEach([500, 750, 1_000], id: \.self) { ml in
                Button("\(ml) ml") { model.updateProfile { $0.bottles.append(BottleProfile(name: "Your \(ml) ml bottle", capacityML: ml)) } }
            }
            Button("Cancel", role: .cancel) {}
        }
        .task {
            if let last = BottleMemory.last(for: bottle.id) { level = last.level }
            if CameraFeed.isAvailable { cameraOn = await feed.start() }
        }
        .onDisappear { feed.stop() }
        .accessibilityIdentifier("screen.26")
    }
}

/// The dashed outline, the water up to the line, and the line with its handle and percent chip (S0304).
private struct BottleGuide: View {
    let level: Double
    let bottle: CGRect
    let overCamera: Bool

    var body: some View {
        let surface = bottle.maxY - bottle.height * level
        // The chip sits on the line, and under it when the line is near the top of the bottle.
        let chipBelow = level > 0.85
        ZStack(alignment: .topLeading) {
            Color.clear
            ZStack(alignment: .bottom) {
                Color.clear
                // The gradient starts at the water line. Thinner over the camera, so the real level shows through.
                WaveFill(level: 1, amplitude: 2).fill(WaterFill.gradient).frame(height: bottle.height * level)
                    .opacity(overCamera ? 0.35 : 1)
            }
            .clipShape(BottleOutline())
            .overlay {
                BottleOutline().stroke(.white, style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [11, 8]))
            }
            .frame(width: bottle.width, height: bottle.height)
            .offset(x: bottle.minX, y: bottle.minY)
            HStack(spacing: 0) {
                Capsule().fill(.white).frame(height: 3)
                Image(systemName: "chevron.up.chevron.down").font(.system(size: 11, weight: .bold)).foregroundStyle(SipColor.action)
                    .frame(width: 24, height: 24).background(.white, in: .circle)
            }
            .frame(width: bottle.width + 110, height: 24)
            .offset(x: bottle.minX - 48, y: surface - 12)
            GuideChip(text: "Water line · \(Int(level * 100))%")
                .frame(height: 0, alignment: chipBelow ? .top : .bottom)
                .padding(.horizontal, SipSpace.xl)
                .offset(y: surface + (chipBelow ? 6 : -6))
        }
        .compositingGroup()
        .shadow(color: .black.opacity(overCamera ? 0.5 : 0), radius: 3)
    }
}

private struct BottleOutline: Shape {
    static let aspect: CGFloat = 124 / 398

    /// Drawn on the pack's 124 by 398 grid: a straight neck, curved shoulders, a body with round lower corners.
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 32, y: 0))
        p.addLine(to: CGPoint(x: 92, y: 0))
        p.addLine(to: CGPoint(x: 92, y: 48))
        p.addCurve(to: CGPoint(x: 124, y: 122), control1: CGPoint(x: 92, y: 74), control2: CGPoint(x: 124, y: 78))
        p.addLine(to: CGPoint(x: 124, y: 370))
        p.addQuadCurve(to: CGPoint(x: 96, y: 398), control: CGPoint(x: 124, y: 398))
        p.addLine(to: CGPoint(x: 28, y: 398))
        p.addQuadCurve(to: CGPoint(x: 0, y: 370), control: CGPoint(x: 0, y: 398))
        p.addLine(to: CGPoint(x: 0, y: 122))
        p.addCurve(to: CGPoint(x: 32, y: 48), control1: CGPoint(x: 0, y: 78), control2: CGPoint(x: 32, y: 74))
        p.closeSubpath()
        return p.applying(CGAffineTransform(translationX: rect.minX, y: rect.minY).scaledBy(x: rect.width / 124, y: rect.height / 398))
    }
}

/// Last scanned level per bottle, kept on this phone only.
enum BottleMemory {
    static func last(for id: UUID) -> (level: Double, date: Date)? {
        guard let values = SharedStore.defaults.array(forKey: "bottle.\(id)") as? [Double], values.count == 2 else { return nil }
        let date = Date(timeIntervalSince1970: values[1])
        return Calendar.current.isDateInToday(date) ? (values[0], date) : nil
    }
    static func save(level: Double, for id: UUID) {
        SharedStore.defaults.set([level, Date().timeIntervalSince1970], forKey: "bottle.\(id)")
    }
}

// MARK: - 49 Point at a drink

/// Vision suggests a drink; the person always confirms. Never auto-logs (D-06).
struct DrinkCameraView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var feed = CameraFeed()
    @State private var cameraOn = false
    @State private var guess: (kind: DrinkKind, label: String, confidence: Double)?
    @State private var volume = 400
    @State private var kindOverride: DrinkKind?
    @Environment(\.dynamicTypeSize) private var typeSize

    /// Vision labels to drink kinds. Labels outside this table are ignored.
    static let labels: [(String, DrinkKind, String)] = [
        ("coffee", .coffee, "Coffee"), ("espresso", .coffee, "Espresso"), ("latte", .coffee, "Latte"), ("cappuccino", .coffee, "Cappuccino"),
        ("tea", .tea, "Tea"), ("juice", .juice, "Juice"), ("orange_juice", .juice, "Orange juice"), ("milk", .milk, "Milk"),
        ("beer", .alcohol, "Beer"), ("wine", .alcohol, "Wine"), ("cocktail", .alcohol, "Cocktail"), ("soda", .softDrink, "Soda"),
        ("water", .water, "Water"), ("bottle", .water, "Bottle of water"), ("glass", .water, "Glass of water"), ("drinking_glass", .water, "Glass of water"),
    ]

    var body: some View {
        let kind = kindOverride ?? guess?.kind ?? .water
        let factor = model.profile.presets.first { $0.kind == kind }?.factorPercent ?? kind.defaultFactorPercent
        let counted = HydrationCatalog.counted(volumeML: volume, factorPercent: factor)
        CaptureScreen(title: "Point at a drink", session: cameraOn ? feed.session : nil,
                      notice: cameraOn ? nil : "Camera is not available here. Pick the drink below.") {
            VStack(spacing: SipSpace.xl) {
                // Without a camera a glass stands for the drink picked below; over the camera only the brackets show.
                Brackets().stroke(Color(hex: 0xFFD75A), style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
                    .overlay {
                        if !cameraOn {
                            GeometryReader { g in PickedGlass(kind: kind, volume: volume).padding(.horizontal, g.size.width * 0.22).padding(.vertical, g.size.height * 0.09) }
                        }
                    }
                    .aspectRatio(222 / 300, contentMode: .fit)
                    .frame(maxHeight: 300)
                    .shadow(color: .black.opacity(cameraOn ? 0.5 : 0), radius: 3)
                    .accessibilityHidden(true)
                if guess != nil || !cameraOn {
                    GuideChip(text: "\(kindOverride == nil ? guess?.label ?? kind.displayName : kind.displayName) · about \(model.fmt(volume))", symbol: kind.symbolName)
                }
            }
            .padding(.horizontal, SipSpace.xl).padding(.vertical, SipSpace.l)
        } panel: {
            VStack(alignment: .leading, spacing: 0) {
                PanelEyebrow(text: guess.map { "LOOKS LIKE · \(Int($0.confidence * 100))% SURE" } ?? (cameraOn ? "LOOKING" : "YOUR DRINK"))
                Menu {
                    Picker("Drink", selection: Binding(get: { kind }, set: { kindOverride = $0 })) {
                        ForEach(DrinkKind.allCases) { Label($0.displayName, systemImage: $0.symbolName).tag($0) }
                    }
                } label: {
                    PanelMenuLabel(title: kind.displayName, symbol: kind.symbolName)
                }
                .accessibilityLabel("Drink")
                .accessibilityValue(kind.displayName)
                if factor != 100 {
                    Text("About \(model.fmt(volume)) in the glass · counts as \(factor)% water")
                        .sipText(.footnote).foregroundStyle(SipColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.bottom, SipSpace.s)
                }
                (typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: SipSpace.s)) : AnyLayout(HStackLayout(spacing: SipSpace.s))) {
                    ForEach([300, 400, 500], id: \.self) { ml in SipChip(title: model.fmt(ml), selected: volume == ml) { volume = ml } }
                }
                Button("Log \(model.fmt(counted))") {
                    model.log(kind, volumeML: volume, source: .camera, factorPercent: factor)
                    dismiss()
                }
                .buttonStyle(.sipPrimary)
                .padding(.vertical, SipSpace.l)
                Text("Works from Control Center or the Camera button. Seen on your iPhone, never uploaded.")
                    .sipText(.caption).foregroundStyle(SipColor.textSecondary)
                    .multilineTextAlignment(.center).frame(maxWidth: .infinity)
            }
        }
        .task {
            guard CameraFeed.isAvailable else { return }
            feed.onFrame = { buffer in
                let request = VNClassifyImageRequest()
                try? VNImageRequestHandler(cvPixelBuffer: buffer).perform([request])
                let hit = (request.results ?? []).lazy.compactMap { obs -> (DrinkKind, String, Double)? in
                    guard obs.confidence > 0.3, let m = Self.labels.first(where: { obs.identifier.contains($0.0) }) else { return nil }
                    return (m.1, m.2, Double(obs.confidence))
                }.first
                if let hit { Task { @MainActor in guess = (hit.0, hit.1, hit.2) } }
            }
            cameraOn = await feed.start()
        }
        .onDisappear { feed.stop() }
        .accessibilityIdentifier("screen.49")
    }
}

/// Four corner marks, 38 pt arms.
private struct Brackets: Shape {
    func path(in r: CGRect) -> Path {
        let arm: CGFloat = 38
        var p = Path()
        for (x, dx) in [(r.minX, arm), (r.maxX, -arm)] {
            for (y, dy) in [(r.minY, arm), (r.maxY, -arm)] {
                p.move(to: CGPoint(x: x + dx, y: y))
                p.addLine(to: CGPoint(x: x, y: y))
                p.addLine(to: CGPoint(x: x, y: y + dy))
            }
        }
        return p
    }
}

/// The drawn glass of S0305, filled to the picked amount.
private struct PickedGlass: View {
    let kind: DrinkKind
    let volume: Int

    var body: some View {
        WaveFill(level: min(Double(volume) / 500, 0.95), amplitude: 3)
            .fill(kind == .water ? AnyShapeStyle(WaterFill.gradient) : AnyShapeStyle(Color(hex: kind.colorHex)))
            .clipShape(Outline())
            .overlay { Outline().stroke(.white.opacity(0.75), lineWidth: 3) }
    }

    private struct Outline: Shape {
        func path(in r: CGRect) -> Path {
            let inset = r.width * 0.12, corner = r.width * 0.12
            var p = Path()
            p.move(to: CGPoint(x: r.minX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX - inset, y: r.maxY - corner))
            p.addQuadCurve(to: CGPoint(x: r.maxX - inset - corner, y: r.maxY), control: CGPoint(x: r.maxX - inset, y: r.maxY))
            p.addLine(to: CGPoint(x: r.minX + inset + corner, y: r.maxY))
            p.addQuadCurve(to: CGPoint(x: r.minX + inset, y: r.maxY - corner), control: CGPoint(x: r.minX + inset, y: r.maxY))
            p.closeSubpath()
            return p
        }
    }
}

// MARK: - 27 Ask Sip

/// Natural language logging. Apple Intelligence understands the sentence when available; otherwise the
/// deterministic parser does. Either way the result is shown before anything counts, and Undo is one tap.
struct AskSipView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    // Gallery S0306 opens with the drawn line typed in; everything else on the screen follows from it.
    @State private var text = Gallery.askLine
    @State private var turns: [Turn] = []
    @FocusState private var focused: Bool
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.colorScheme) private var scheme

    struct Turn: Identifiable {
        let id = UUID()
        let question: String
        let answer: String
        let items: [AskSipParser.Item]
    }

    var body: some View {
        let line = text.trimmingCharacters(in: .whitespaces)
        // What the parser already reads in the typed line. Send logs exactly these, so the receipt can show them first.
        let draft: [AskSipParser.Item] = if case .log(let items) = AskSipParser.parse(line) { items } else { [] }
        ScrollView {
            VStack(alignment: .leading, spacing: SipSpace.m) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: SipSpace.xs) {
                        Text(onDevice ? "RUNS ON YOUR IPHONE" : "RUNS ON YOUR IPHONE, SIMPLE MODE")
                            .sipText(.goalLabel).foregroundStyle(SipColor.textSecondary)
                        Text("Ask Sip").sipText(.sectionTitle).foregroundStyle(SipColor.textPrimary).accessibilityAddTraits(.isHeader)
                    }
                    Spacer(minLength: SipSpace.s)
                    RoundGlassButton(symbol: "xmark", label: "Close", recipe: scheme == .dark ? .dark : .lightSolid) { dismiss() }
                }
                ForEach(turns) { turn in
                    bubble(turn.question)
                    VStack(alignment: .leading, spacing: SipSpace.m) {
                        Text(turn.answer).sipText(.body).foregroundStyle(SipColor.textPrimary)
                        rows(turn.items)
                    }
                    .receiptCard()
                }
                // The whole line, since the field shows only part of a long one. VoiceOver reads it in the field.
                if !draft.isEmpty { bubble(line).accessibilityHidden(true) }
                VStack(alignment: .leading, spacing: SipSpace.s) {
                    (typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: SipSpace.s)) : AnyLayout(HStackLayout(spacing: SipSpace.s))) {
                        chip("Why a higher goal?")
                        chip("Plan my day")
                    }
                    chip("Undo last")
                }
                if !draft.isEmpty { VStack(spacing: SipSpace.l) { rows(draft) }.receiptCard() }
            }
            .padding(.horizontal, SipSpace.margin).padding(.top, SipSpace.xl).padding(.bottom, SipSpace.m)
        }
        .scrollBounceBehavior(.basedOnSize)
        // The newest answer stays in view as the conversation grows.
        .defaultScrollAnchor(.bottom, for: .sizeChanges)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: SipSpace.m) {
                HStack(spacing: SipSpace.s) {
                    TextField("Tell me what you drank", text: $text,
                              prompt: Text(typeSize.isAccessibilitySize ? "A drink" : "Tell me what you drank").foregroundStyle(SipColor.textSecondary))
                        .accessibilityLabel("Tell me what you drank")
                        .sipText(.body).foregroundStyle(SipColor.textPrimary)
                        .focused($focused).submitLabel(.send).onSubmit(send)
                        .frame(minHeight: 44).contentShape(.accessibility, .rect)
                    Button { send() } label: {
                        Image(systemName: "arrow.up").font(.system(size: 15, weight: .bold)).foregroundStyle(.white)
                            .frame(width: 30, height: 30).background(SipColor.action, in: .circle)
                            .minTapTarget()
                    }
                    .accessibilityLabel("Send").disabled(line.isEmpty).opacity(line.isEmpty ? 0.45 : 1)
                }
                .padding(.leading, SipSpace.l).padding(.trailing, 10).padding(.vertical, 5)
                .background(SipColor.surfaceRaised, in: .rect(cornerRadius: 24))
                // The whole rounded field takes the tap, not only the line of text in it.
                .contentShape(.rect).onTapGesture { focused = true }
                // The same as Send, with the amount it will count.
                if !draft.isEmpty { Button("Log \(model.fmt(draft.reduce(0) { $0 + counted($1) }))", action: send).buttonStyle(.sipPrimary) }
            }
            .padding(.horizontal, SipSpace.margin).padding(.vertical, SipSpace.s)
            .background(SipColor.surface)
        }
        // S0306 draws the sheet from y 388 of 874. Solid, so nothing sits on the moving scene (D-55).
        .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.fraction(0.6), .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(SipColor.surface)
        // The Gallery still keeps the keyboard down so the whole sheet shows.
        .onAppear { focused = Gallery.askLine.isEmpty }
        .accessibilityIdentifier("screen.27")
    }

    private var onDevice: Bool { SystemLanguageModel.default.isAvailable }

    private func chip(_ title: String) -> some View {
        SipChip(title: title, selected: false) { text = title; send() }
    }

    private func bubble(_ line: String) -> some View {
        Text(line).sipText(.body).foregroundStyle(.white)
            .padding(.horizontal, 14).padding(.vertical, 9)
            .background(SipColor.action, in: .rect(cornerRadius: 18))
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.leading, SipSpace.xxl)
    }

    /// What this drink adds to today: the person's own factor for the kind, as the log uses.
    private func counted(_ item: AskSipParser.Item) -> Int {
        let factor = model.profile.presets.first { $0.kind == item.kind }?.factorPercent ?? item.kind.defaultFactorPercent
        return HydrationCatalog.counted(volumeML: item.volumeML, factorPercent: factor)
    }

    /// One receipt row per drink; the same drink said twice reads "Water x 2".
    private func rows(_ items: [AskSipParser.Item]) -> some View {
        let kinds = items.reduce(into: [AskSipParser.Item]()) { if !$0.contains($1) { $0.append($1) } }
        return ForEach(kinds, id: \.self) { item in
            let count = items.count { $0 == item }
            let volume = item.volumeML * count, adds = counted(item) * count
            (typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())) {
                Text(item.kind.displayName + (count > 1 ? " x \(count)" : "")).sipText(.body).foregroundStyle(SipColor.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(model.fmt(volume) + (adds == volume ? "" : " · counts \(model.fmt(adds))"))
                    .sipText(.rowTitleSmall).foregroundStyle(SipColor.textPrimary)
            }
            .accessibilityElement(children: .combine)
        }
    }

    private func send() {
        let question = text.trimmingCharacters(in: .whitespaces)
        guard !question.isEmpty else { return }
        text = ""
        Task {
            let command = await AskSipBrain.understand(question)
            turns.append(answer(question, command))
        }
    }

    private func answer(_ q: String, _ command: AskSipParser.Command) -> Turn {
        switch command {
        case .log(let items):
            for item in items { model.log(item.kind, volumeML: item.volumeML, source: .askSip) }
            let total = items.reduce(0) { $0 + counted($1) }
            return Turn(question: q, answer: "Got it, all logged. Counts as \(model.fmt(total)). You are at \(model.percentToday)% for today.", items: items)
        case .undoLast:
            let removed = model.undoLast()
            return Turn(question: q, answer: removed.map { "Removed \(model.fmt($0.volumeML)) of \($0.kind.displayName.lowercased())." } ?? "Nothing to undo today.", items: [])
        case .whyGoal:
            return Turn(question: q, answer: model.goal.lines.joined(separator: "\n"), items: [])
        case .planDay:
            let plan = model.plan.filter { $0.minuteOfDay > model.minuteOfDay && !$0.held }
                .map { "\(clock($0.minuteOfDay)) · \($0.reason) · \(model.fmt($0.suggestedML))" }
            return Turn(question: q, answer: plan.isEmpty ? "Nothing more planned today." : plan.joined(separator: "\n"), items: [])
        case .total:
            return Turn(question: q, answer: "\(model.fmt(model.countedToday)) of \(model.fmt(model.goalML)) so far, \(model.percentToday)%.", items: [])
        case .unknown:
            return Turn(question: q, answer: "I did not catch a drink there. Try \u{201C}two glasses of water\u{201D} or \u{201C}a 300 ml coffee\u{201D}.", items: [])
        }
    }
}

private extension View {
    func receiptCard() -> some View {
        padding(SipSpace.l).frame(maxWidth: .infinity, alignment: .leading)
            .background(SipColor.cardSoft, in: .rect(cornerRadius: SipRadius.card))
    }
}

/// Uses the on-device model to rewrite free text into the parser's simple form, then always parses with
/// the deterministic parser, so amounts never come from the model unchecked.
enum AskSipBrain {
    static func understand(_ text: String) async -> AskSipParser.Command {
        let direct = AskSipParser.parse(text)
        guard case .unknown = direct, SystemLanguageModel.default.isAvailable else { return direct }
        let session = LanguageModelSession(instructions: """
            Rewrite the person's message as a short list of drinks like "2 glasses of water and a 350 ml latte". \
            Use only drinks they said they drank. If there are none, answer "none".
            """)
        guard let rewritten = try? await session.respond(to: text).content else { return direct }
        return AskSipParser.parse(rewritten)
    }
}

// MARK: - 09 Drinks and cups

struct DrinksAndCupsView: View {
    @Environment(AppModel.self) private var model
    @State private var search = ""

    var body: some View {
        let presets = model.profile.presets.filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) }
        List {
            ListTitle("Drinks and cups")
            Section {
                ForEach(presets) { p in
                    NavigationLink(value: Route.editPreset(p.id)) {
                        HStack(spacing: SipSpace.s) {
                            SettingLabel(symbol: p.kind.symbolName, tint: p.tileTint, title: p.name,
                                         subtitle: "\(model.fmt(p.sizeML)) · \(p.factorPercent == 0 ? "not counted" : "counts \(p.factorPercent)%")")
                            Spacer(minLength: SipSpace.s)
                            Button {
                                model.updateProfile { profile in
                                    if let i = profile.presets.firstIndex(where: { $0.id == p.id }) { profile.presets[i].starred.toggle() }
                                }
                            } label: {
                                Image(systemName: p.starred ? "star.fill" : "star")
                                    .foregroundStyle(p.starred ? SipColor.warmth : SipColor.textSecondary)
                                    .minTapTarget()
                            }
                                .buttonStyle(.plain)
                                .accessibilityLabel(p.starred ? "Unstar \(p.name)" : "Star \(p.name)")
                        }
                    }
                    .navigationLinkIndicatorVisibility(.hidden)
                    .settingRow()
                }
                .onMove { from, to in model.updateProfile { $0.presets.move(fromOffsets: from, toOffset: to) } }
            } footer: {
                ListNote("Starred drinks show first when you log. Each cup remembers its own size.")
            }
        }
        .searchable(text: $search, prompt: "Search drinks")
        .searchToolbarBehavior(.minimize)
        .navigationTitle("Drinks and cups")
        .plainList(titleInPage: true)
        .settingList()
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink(value: Route.editPreset(nil)) { Text("Add") }.accessibilityLabel("Add a drink")
            }
        }
        .accessibilityIdentifier("screen.09")
    }
}

extension DrinkKind {
    /// The pack's icon tile colour per kind (S0705, S0709). A drink's own colour stays its cup colour elsewhere.
    var tileTint: Color {
        switch self {
        case .water: SipColor.action
        case .sparkling, .softDrink: SipColor.teal
        case .coconutWater: SipColor.success
        case .tea: SipColor.warmth
        case .coffee: SipColor.brown
        case .milk: SipColor.violet
        case .juice: SipColor.coral
        case .alcohol: SipColor.danger
        }
    }
}

extension DrinkPreset {
    /// The colour picked in Edit drink; an unpicked one (still the kind's own) keeps the pack's tile colour.
    var tileTint: Color { colorHex == kind.colorHex ? kind.tileTint : Color(hex: colorHex) }
}

// MARK: - 36 Edit drink

struct EditPresetView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let presetID: UUID?
    @State private var draft = DrinkPreset(name: "", kind: .water, sizeML: 250)
    @State private var loaded = false

    // Brown is one step off tea's own colour, or picking it for tea would read as not picked.
    static let colors: [UInt32] = [0x3B9BFF, 0x2FC6B4, 0xC98B4B, 0x7FBF5F, 0xFFB020, 0xFF7A8C, 0xB07CFF]
    static let colorNames = ["Blue", "Teal", "Brown", "Green", "Amber", "Pink", "Purple"]

    var body: some View {
        Form {
            Section {
                Group {
                    HStack(spacing: SipSpace.s) {
                        SettingLabel(title: "Name")
                        TextField("Name", text: $draft.name).multilineTextAlignment(.trailing).font(.settingValue)
                            .foregroundStyle(SipColor.textSecondary)
                    }
                    SettingPicker(title: "Kind", value: draft.kind.displayName, selection: kindBinding) {
                        ForEach(DrinkKind.allCases) { Label($0.displayName, systemImage: $0.symbolName).tag($0) }
                    }
                }
                .settingRow()
            }
            Section(plain: "Colour") {
                HStack {
                    ForEach(Self.colors, id: \.self) { c in
                        Circle().fill(Color(hex: c)).frame(width: 32, height: 32)
                            .overlay(Circle().stroke(SipColor.textPrimary, lineWidth: draft.colorHex == c ? 3 : 0))
                            .onTapGesture { draft.colorHex = c }
                            .accessibilityLabel(Self.colorNames[Self.colors.firstIndex(of: c)!])
                            .accessibilityAddTraits(draft.colorHex == c ? [.isSelected, .isButton] : .isButton)
                    }
                }
            }
            Section(plain: "Cup size") {
                HStack {
                    SettingLabel(title: model.fmt(draft.sizeML))
                    Spacer(minLength: SipSpace.s)
                    CompactStepper(label: "Cup size", value: $draft.sizeML, range: 10...2_000, step: model.unit == .ml ? 10 : 30, spoken: { Units.spoken($0, model.unit) })
                }
                .settingRow(vertical: 2)
            }
            Section(plain: "Counts toward your goal") {
                HStack {
                    SettingLabel(title: "\(draft.factorPercent)%",
                                 subtitle: "Counts as \(model.fmt(HydrationCatalog.counted(volumeML: draft.sizeML, factorPercent: draft.factorPercent)))")
                    Spacer(minLength: SipSpace.s)
                    CompactStepper(label: "Counts toward your goal", value: $draft.factorPercent, range: 0...100, step: 5, spoken: { "\($0) percent" })
                }
                .settingRow(vertical: 4)
            }
            if presetID != nil {
                Section {
                    Button(role: .destructive) {
                        model.updateProfile { $0.presets.removeAll { $0.id == presetID } }
                        dismiss()
                    } label: { Text("Delete drink").font(.settingTitle).foregroundStyle(SipColor.dangerText) }
                    .settingRow()
                }
            }
        }
        .navigationTitle(presetID == nil ? "New drink" : "Edit drink")
        .plainList()
        .settingList()
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    let name = draft.name.trimmingCharacters(in: .whitespaces)
                    draft.name = name.isEmpty ? draft.kind.displayName : name
                    model.updateProfile { p in
                        if let i = p.presets.firstIndex(where: { $0.id == draft.id }) { p.presets[i] = draft } else { p.presets.append(draft) }
                    }
                    dismiss()
                }
            }
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            if let id = presetID, let p = model.profile.presets.first(where: { $0.id == id }) { draft = p }
        }
        .accessibilityIdentifier("screen.36")
    }

    /// A new kind brings its own share and colour unless the person set them. Not onChange: loading a preset fires that too.
    private var kindBinding: Binding<DrinkKind> {
        Binding(get: { draft.kind }, set: { new in
            if draft.factorPercent == draft.kind.defaultFactorPercent { draft.factorPercent = new.defaultFactorPercent }
            if draft.colorHex == draft.kind.colorHex { draft.colorHex = new.colorHex }
            draft.kind = new
        })
    }
}
