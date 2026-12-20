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
        container = (try? SharedStore.makeContainer(inMemory: false)) ?? (try! SharedStore.makeContainer(inMemory: true))
        SharedStore.linkContext = container.mainContext
        WatchLink.shared.onReceive = { [weak self] in self?.reload() }
        WatchLink.shared.activate()
        reload()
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
        _ = LedgerService.undoLast(in: container.mainContext)
        lastLogged = nil
        reload()
    }

    func reload() {
        snapshot = LedgerService.snapshot(in: container.mainContext)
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
                    ZStack {
                        Circle().stroke(Color.blue.opacity(0.25), lineWidth: 10)
                        Circle().trim(from: 0, to: progress).stroke(Color.blue, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                        VStack(spacing: 0) {
                            Text(Units.number(model.countedML, model.snapshot.unit)).font(.title2.bold()).monospacedDigit()
                            Text("of \(Units.amount(model.goalML, model.snapshot.unit))").font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                    .frame(width: 110, height: 110)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(model.countedML) of \(model.goalML) millilitres")
                    HStack {
                        Button("+250") { model.log(250) }.tint(.blue)
                        Button("+500") { model.log(500) }.tint(.blue)
                    }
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
