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
        .accessibilityLabel("Poured \(ml) millilitres")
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
                        .accessibilityValue("\(ml) millilitres")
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

    private var bottles: [BottleProfile] {
        model.profile.bottles.isEmpty ? [BottleProfile(id: UUID(uuidString: "00000000-0000-0000-0000-00000000b750")!, name: "Your 750 ml bottle", capacityML: 750)]
                                      : model.profile.bottles
    }

    var body: some View {
        let bottle = bottles.first { $0.id == bottleID } ?? bottles[0]
        let last = BottleMemory.last(for: bottle.id)
        let leftML = Int((level * Double(bottle.capacityML)).rounded())
        let drunk = max(0, Int(((last?.level ?? 1) - level) * Double(bottle.capacityML)))
        NavigationStack {
            VStack(spacing: 0) {
                GeometryReader { geo in
                    ZStack(alignment: .topLeading) {
                        if cameraOn { CameraPreview(session: feed.session) } else {
                            LinearGradient(colors: [SipColor.ink, SipColor.action], startPoint: .top, endPoint: .bottom)
                            Text("Camera is not available here. Drag the line to match your bottle.")
                                .font(SipFont.footnote).foregroundStyle(.white).padding(SipSpace.l)
                        }
                        Rectangle().fill(SipColor.accentWater).frame(height: 3)
                            .offset(y: geo.size.height * (1 - level))
                        Text("Water line · \(Int(level * 100))%").font(SipFont.caption).foregroundStyle(.white)
                            .padding(6).background(.black.opacity(0.4), in: .capsule)
                            .offset(x: SipSpace.l, y: geo.size.height * (1 - level) - 30)
                    }
                    .contentShape(.rect)
                    .gesture(DragGesture(minimumDistance: 0).onChanged { v in
                        level = min(max(1 - v.location.y / geo.size.height, 0), 1)
                    })
                    .accessibilityElement()
                    .accessibilityLabel("Water line")
                    .accessibilityValue("\(Int(level * 100)) percent full")
                    .accessibilityAdjustableAction { d in level = min(max(level + (d == .increment ? 0.05 : -0.05), 0), 1) }
                }
                .frame(height: 360)
                VStack(alignment: .leading, spacing: SipSpace.m) {
                    Text("RECOGNISED").font(SipFont.caption).foregroundStyle(SipColor.textSecondary)
                    Menu {
                        ForEach(bottles) { b in Button(b.name) { bottleID = b.id } }
                        Button("Add a bottle…") { addingBottle = true }
                    } label: {
                        Label(bottle.name, systemImage: "waterbottle.fill").font(SipFont.headline)
                    }
                    HStack {
                        StatTile(title: "Left in bottle", value: model.fmt(leftML))
                        StatTile(title: last.map { "Drunk since \($0.date.formatted(date: .omitted, time: .shortened))" } ?? "Drunk from full",
                                 value: model.fmt(drunk))
                    }
                    Button("Log \(model.fmt(drunk))") {
                        model.log(.water, volumeML: drunk, source: .scan)
                        BottleMemory.save(level: level, for: bottle.id)
                        dismiss()
                    }
                    .buttonStyle(.sipPrimary)
                    .disabled(drunk < 10)
                    Button("Save level without logging") { BottleMemory.save(level: level, for: bottle.id); dismiss() }
                        .frame(maxWidth: .infinity)
                    Text("Measured on your iPhone. Photos never leave it.").font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
                }
                .padding(SipSpace.xl)
                Spacer(minLength: 0)
            }
            .navigationTitle("Scan bottle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }.accessibilityLabel("Close")
                }
            }
            .alert("Bottle size", isPresented: $addingBottle) {
                ForEach([500, 750, 1_000], id: \.self) { ml in
                    Button("\(ml) ml") { model.updateProfile { $0.bottles.append(BottleProfile(name: "Your \(ml) ml bottle", capacityML: ml)) } }
                }
                Button("Cancel", role: .cancel) {}
            }
        }
        .task {
            if let last = BottleMemory.last(for: bottle.id) { level = last.level }
            if CameraFeed.isAvailable { cameraOn = await feed.start() }
        }
        .onDisappear { feed.stop() }
        .accessibilityIdentifier("screen.26")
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
        NavigationStack {
            VStack(spacing: 0) {
                ZStack(alignment: .bottomLeading) {
                    if cameraOn { CameraPreview(session: feed.session) } else {
                        LinearGradient(colors: [SipColor.ink, SipColor.action], startPoint: .top, endPoint: .bottom)
                            .overlay { Text("Camera is not available here. Pick the drink below.").font(SipFont.footnote).foregroundStyle(.white).padding() }
                    }
                    if let guess {
                        Text("\(guess.label) · \(Int(guess.confidence * 100))% sure").font(SipFont.caption).foregroundStyle(.white)
                            .padding(8).background(.black.opacity(0.45), in: .capsule).padding(SipSpace.l)
                    }
                }
                .frame(height: 340)
                .clipped()
                VStack(alignment: .leading, spacing: SipSpace.m) {
                    Text(guess == nil ? "LOOKING" : "RECOGNISED").font(SipFont.caption).foregroundStyle(SipColor.textSecondary)
                    Picker("Drink", selection: Binding(get: { kind }, set: { kindOverride = $0 })) {
                        ForEach(DrinkKind.allCases) { Label($0.displayName, systemImage: $0.symbolName).tag($0) }
                    }
                    .pickerStyle(.menu)
                    Text("About \(model.fmt(volume)) in the glass · counts as \(factor)% water")
                        .font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
                    HStack {
                        ForEach([300, 400, 500], id: \.self) { ml in SipChip(title: model.fmt(ml), selected: volume == ml) { volume = ml } }
                    }
                    Button("Log \(model.fmt(counted))") {
                        model.log(kind, volumeML: volume, source: .camera, factorPercent: factor)
                        dismiss()
                    }
                    .buttonStyle(.sipPrimary)
                    Text("Works from Control Center or the Camera button. Seen on your iPhone, never uploaded.")
                        .font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
                }
                .padding(SipSpace.xl)
                Spacer(minLength: 0)
            }
            .navigationTitle("Point at a drink")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }.accessibilityLabel("Close")
                }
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

// MARK: - 27 Ask Sip

/// Natural language logging. Apple Intelligence understands the sentence when available; otherwise the
/// deterministic parser does. Either way the result is shown before anything counts, and Undo is one tap.
struct AskSipView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var turns: [Turn] = []
    @FocusState private var focused: Bool

    struct Turn: Identifiable {
        let id = UUID()
        let question: String
        let answer: String
        let items: [AskSipParser.Item]
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: SipSpace.l) {
                    Label(onDevice ? "Runs on your iPhone" : "Runs on your iPhone, simple mode", systemImage: "lock.fill")
                        .font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
                    ForEach(turns) { turn in
                        Text(turn.question).font(SipFont.body).padding(SipSpace.m)
                            .background(SipColor.action.opacity(0.15), in: .rect(cornerRadius: 16))
                            .frame(maxWidth: .infinity, alignment: .trailing)
                        VStack(alignment: .leading, spacing: SipSpace.s) {
                            Text(turn.answer).font(SipFont.body)
                            ForEach(Array(turn.items.enumerated()), id: \.offset) { _, item in
                                HStack {
                                    Text(item.kind.displayName).font(SipFont.headline)
                                    Spacer()
                                    Text("\(model.fmt(item.volumeML)) × \(item.kind.defaultFactorPercent)%").font(SipFont.footnote)
                                }
                            }
                        }
                        .padding(SipSpace.m)
                        .background(SipColor.surfaceRaised, in: .rect(cornerRadius: 16))
                    }
                    HStack {
                        chip("Why a higher goal?")
                        chip("Plan my day")
                        chip("Undo last")
                    }
                }
                .padding(SipSpace.xl)
            }
            .safeAreaInset(edge: .bottom) {
                HStack {
                    TextField("Tell me what you drank", text: $text)
                        .textFieldStyle(.roundedBorder).focused($focused).submitLabel(.send)
                        .onSubmit(send)
                    Button { send() } label: { Image(systemName: "arrow.up.circle.fill").font(.title) }
                        .accessibilityLabel("Send").disabled(text.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                .padding(SipSpace.m)
                .background(.bar)
            }
            .navigationTitle("Ask Sip")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }.accessibilityLabel("Close")
                }
            }
            .onAppear { focused = true }
        }
        .accessibilityIdentifier("screen.27")
    }

    private var onDevice: Bool { SystemLanguageModel.default.isAvailable }

    private func chip(_ title: String) -> some View {
        Button(title) { text = title; send() }.buttonStyle(.bordered).font(.caption)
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
            let counted = items.reduce(0) { $0 + $1.countedML }
            return Turn(question: q, answer: "Got it, all logged. Counts as \(model.fmt(counted)). You are at \(model.percentToday)% for today.", items: items)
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
                            SettingLabel(symbol: p.kind.symbolName, tint: p.kind.tileTint, title: p.name,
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

// MARK: - 36 Edit drink

struct EditPresetView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let presetID: UUID?
    @State private var draft = DrinkPreset(name: "", kind: .water, sizeML: 250)
    @State private var loaded = false

    static let colors: [UInt32] = [0x3B9BFF, 0x2FC6B4, 0xC98B4A, 0x7FBF5F, 0xFFB020, 0xFF7A8C, 0xB07CFF]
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
                    SettingPicker(title: "Kind", value: draft.kind.displayName, selection: $draft.kind) {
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
                    CompactStepper(label: "Cup size", value: $draft.sizeML, range: 10...2_000, step: 10, spoken: { "\($0) millilitres" })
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
                    } label: { Text("Delete drink").font(.settingTitle) }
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
        .onChange(of: draft.kind) { old, new in
            if draft.factorPercent == old.defaultFactorPercent { draft.factorPercent = new.defaultFactorPercent }
        }
        .accessibilityIdentifier("screen.36")
    }
}
