import SipCore
import SwiftData
import SwiftUI
import WidgetKit

/// 48 Watch: ring, +250 and +500, the Digital Crown for any amount, and Undo. It keeps its own store
/// so it works away from the phone, and sends each drink to the phone by id.
@main
struct SipWatchApp: App {
    @State private var model = WatchModel()

    var body: some Scene {
        WindowGroup {
            WatchHome().environment(model)
        }
    }
}

@MainActor @Observable
final class WatchModel {
    let container: ModelContainer
    private(set) var snapshot: LedgerSnapshot = .placeholder
    var lastLogged: DrinkEntry?

    init() {
        container = Self.makeContainer()
        SharedStore.linkContext = container.mainContext
        WatchLink.shared.onReceive = { [weak self] in self?.reload() }
        WatchLink.shared.onActivate = { [weak self] in self?.reload() }
        WatchLink.shared.activate()
        reload()
    }

    private static var isFixture: Bool {
        #if DEBUG
        UserDefaults.standard.string(forKey: "SipFixture") != nil
        #else
        false
        #endif
    }

    private static func makeContainer() -> ModelContainer {
        #if DEBUG
        // `-SipFixture <name>` (evidence only, TU6.03): an in-memory store with the phone fixture's six drinks today,
        // counted 1,450 ml, so the Watch total can be checked against the phone's S0201.
        if UserDefaults.standard.string(forKey: "SipFixture") != nil {
            let fixture = try! SharedStore.makeContainer(inMemory: true)
            for (kind, ml) in [(DrinkKind.water, 250), (.coffee, 180), (.water, 300), (.tea, 240), (.water, 270), (.sparkling, 270)] {
                _ = LedgerService.log(kind, volumeML: ml, source: .watch, in: fixture.mainContext)
            }
            return fixture
        }
        #endif
        return (try? SharedStore.makeContainer(inMemory: false)) ?? (try! SharedStore.makeContainer(inMemory: true))
    }

    func log(_ ml: Int) {
        guard let entry = LedgerService.log(.water, volumeML: ml, source: .watch, in: container.mainContext) else { return }
        lastLogged = entry
        PhoneToday.count(entry.countedML, on: entry.dayKey)
        WatchLink.shared.send(entry)
        reload()
    }

    func undo() {
        if let undone = LedgerService.undoLast(in: container.mainContext) {
            PhoneToday.count(-undone.countedML, on: undone.dayKey)
            WatchLink.shared.send(undone, deleted: true)
        }
        lastLogged = nil
        reload()
    }

    func reload() {
        snapshot = LedgerService.snapshot(in: container.mainContext, phone: Self.isFixture ? nil : PhoneToday.stored)
        // Undo removes the newest drink, so it goes when the phone has already removed the one it was for.
        if let last = lastLogged, !snapshot.entries.contains(where: { $0.id == last.id }) { lastLogged = nil }
        WatchLink.shared.sendList(snapshot.entries)
        WidgetCenter.shared.reloadAllTimelines()
    }
}

struct WatchHome: View {
    @Environment(WatchModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @State private var crownML = 250.0
    @State private var choosing = false

    var body: some View {
        let s = model.snapshot
        NavigationStack {
            ScrollView {
                VStack(spacing: 8) {
                    // 8.3: a round MiniWater at the real level with the total over it.
                    ZStack {
                        MiniWater(level: s.progress, fish: [], corner: 0, track: Color.white.opacity(0.08)).clipShape(.circle)
                        Circle().stroke(Color.white.opacity(0.18), lineWidth: 1)
                        VStack(spacing: 0) {
                            Text(Units.number(s.countedML, s.unit))
                                .font(.system(size: 30, weight: .heavy, design: .rounded)).monospacedDigit()
                                .contentTransition(.numericText(value: Double(s.countedML)))
                            Text("of \(Units.amount(s.goalML, s.unit))").font(.caption2.weight(.medium))
                        }
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.35), radius: 2)
                    }
                    .frame(width: 124, height: 124)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(Units.amount(s.countedML, s.unit)) of \(Units.amount(s.goalML, s.unit))")
                    HStack {
                        add(250)
                        add(500)
                    }
                    .font(.headline)
                    .foregroundStyle(Color(red: 0x7F / 255, green: 0xD3 / 255, blue: 0xFF / 255))
                    .tint(Color(red: 0x1E / 255, green: 0x5A / 255, blue: 0x7A / 255))
                    Button("Other amount") { choosing = true }
                    if model.lastLogged != nil {
                        Button("Undo", role: .destructive) { model.undo() }
                    }
                }
            }
            .navigationTitle("Sip")
            .sheet(isPresented: $choosing) {
                VStack {
                    Text(Units.amount(Int(crownML), s.unit)).font(.title.bold()).monospacedDigit()
                        .focusable()
                        .digitalCrownRotation($crownML, from: 50, through: 1_000, by: 50, sensitivity: .medium, isContinuous: false)
                    Button("Log") { model.log(Int(crownML)); choosing = false }.tint(.blue)
                }
            }
        }
        // A new day may have begun since the app was last looked at.
        .onChange(of: scenePhase) { if scenePhase == .active { model.reload() } }
    }

    private func add(_ ml: Int) -> some View {
        Button("+\(Units.number(ml, model.snapshot.unit))") { model.log(ml) }
            .accessibilityLabel("Add \(Units.amount(ml, model.snapshot.unit)) of water")
    }
}
