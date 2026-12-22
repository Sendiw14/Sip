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

    /// The phone's goal wins when it sent one today, so both rings agree.
    var goalML: Int {
        WatchLink.shared.phoneDayKey == todayKey ? (WatchLink.shared.phoneGoalML ?? snapshot.goalML) : snapshot.goalML
    }

    /// Phone total plus drinks logged here that the phone has not counted yet is unknowable without ids,
    /// so the larger of the two totals is shown; both stores converge once transfers land.
    var countedML: Int {
        let phone = WatchLink.shared.phoneDayKey == todayKey ? (WatchLink.shared.phoneCountedML ?? 0) : 0
        return max(phone, snapshot.countedML)
    }

    var todayKey: String {
        DayBucketing.dayKey(for: .now, timeZone: .current, dayStartMinutes: LedgerService.profile(in: container.mainContext).dayStartMinutes)
    }

    func log(_ ml: Int) {
        guard let entry = LedgerService.log(.water, volumeML: ml, source: .watch, in: container.mainContext) else { return }
        lastLogged = entry
        WatchLink.shared.send(entry)
        reload()
    }

    func undo() {
        if let undone = LedgerService.undoLast(in: container.mainContext) { WatchLink.shared.send(undone, deleted: true) }
        lastLogged = nil
        reload()
    }

    func reload() {
        snapshot = LedgerService.snapshot(in: container.mainContext)
        WatchLink.shared.sendList(snapshot.entries)
        WidgetCenter.shared.reloadAllTimelines()
    }
}

struct WatchHome: View {
    @Environment(WatchModel.self) private var model
    @State private var crownML = 250.0
    @State private var choosing = false

    var body: some View {
        let progress = model.goalML > 0 ? min(1, Double(model.countedML) / Double(model.goalML)) : 0
        NavigationStack {
            ScrollView {
                VStack(spacing: 8) {
                    // 8.3: a round MiniWater at the real level with the total over it.
                    ZStack {
                        MiniWater(level: progress, fish: [], corner: 0, track: Color.white.opacity(0.08)).clipShape(.circle)
                        Circle().stroke(Color.white.opacity(0.18), lineWidth: 1)
                        VStack(spacing: 0) {
                            Text(Units.number(model.countedML, model.snapshot.unit))
                                .font(.system(size: 30, weight: .heavy, design: .rounded)).monospacedDigit()
                                .contentTransition(.numericText(value: Double(model.countedML)))
                            Text("of \(Units.amount(model.goalML, model.snapshot.unit))").font(.caption2.weight(.medium))
                        }
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.35), radius: 2)
                    }
                    .frame(width: 124, height: 124)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(model.countedML) of \(model.goalML) millilitres")
                    HStack {
                        Button("+250") { model.log(250) }
                        Button("+500") { model.log(500) }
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
                    Text("\(Int(crownML)) ml").font(.title.bold()).monospacedDigit()
                        .focusable()
                        .digitalCrownRotation($crownML, from: 50, through: 1_000, by: 50, sensitivity: .medium, isContinuous: false)
                    Button("Log") { model.log(Int(crownML)); choosing = false }.tint(.blue)
                }
            }
        }
    }
}
