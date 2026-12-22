import SipCore
import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(ReefWorld.self) private var world
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shakeShot: ShakeShot?
    @State private var galleryDelete = Gallery.opensDeleteSheet

    var body: some View {
        Group {
            if let page = Gallery.page {
                GalleryPage(name: page)
            } else if Gallery.launchRoute != nil {
                GalleryRouteHost()
            } else if case .today = Gallery.launch?.show {
                GalleryRouteHost()
            } else if model.profile.onboardingDone {
                MainTabs()
                    .transition(.opacity)
            } else {
                OnboardingFlow()
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.35), value: model.profile.onboardingDone)
        .modifier(MomentRouter())
        .onReceive(NotificationCenter.default.publisher(for: .sipDidShake)) { note in
            // Only one sheet at a time: a shake during another sheet is ignored.
            guard model.moment == nil else { return }
            shakeShot = ShakeShot(image: note.object as? UIImage)
        }
        .sheet(item: $shakeShot) { FeedbackComposer(image: $0.image) }
        .sheet(isPresented: $galleryDelete) { DeleteAllSheet() }
        .tint(SipColor.link)
        .preferredColorScheme(model.profile.appearance == .light ? .light : model.profile.appearance == .dark ? .dark : nil)
        .task {
            model.replanNudges()
            await model.refreshServices()
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(30))
                model.tick()
            }
        }
        // One world for Today and Reef (TU3.01): synced here, read by both.
        .onChange(of: model.fishToday, initial: true) { syncWorld() }
        .onChange(of: model.reef.foundIDs) { syncWorld() }
        .onChange(of: scenePhase, initial: true) { world.pause(.background, scenePhase != .active) }
        .onChange(of: model.selectedTab, initial: true) { world.pause(.hiddenTab, ![.today, .reef].contains(model.selectedTab)) }
        // Section 10 idle cost: no scene frames behind a full-screen cover. (Plus welcome draws its own world.)
        .onChange(of: model.moment?.isCover == true, initial: true) { _, covered in world.pause(.cover, covered) }
        .onChange(of: scenePhase) {
            if scenePhase == .active {
                model.tick()
                model.reloadFromStore()
                Task { await model.syncHealth() }
                model.askAboutWatch()
                model.replanNudges()
                Task { await model.refreshServices() }
            }
        }
    }
}

extension RootView {
    private func syncWorld() {
        world.sync(fishCount: model.fishToday, foundIDs: model.reef.foundIDs, reduceMotion: reduceMotion)
    }
}

/// 40: shake anywhere to send feedback with a screenshot. Nothing leaves the phone unless the person shares it.
struct ShakeShot: Identifiable {
    let id = UUID()
    let image: UIImage?
}

extension Notification.Name {
    static let sipDidShake = Notification.Name("sipDidShake")
}

extension UIWindow {
    open override func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
        guard motion == .motionShake else { return super.motionEnded(motion, with: event) }
        let image = UIGraphicsImageRenderer(bounds: bounds).image { _ in drawHierarchy(in: bounds, afterScreenUpdates: false) }
        NotificationCenter.default.post(name: .sipDidShake, object: image)
    }
}

struct MainTabs: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var scheme

    /// By day the tab bar on Today and Reef stands on bright water and sand in Dark Mode too, where its white labels
    /// measured 2.45:1. The night scene keeps the system's choice, and so does light mode: a scheme set here drops the
    /// blue of the selected tab.
    private var sceneBar: ColorScheme? {
        guard scheme == .dark else { return nil }
        return LightingClock.lighting(minute: model.minuteOfDay, appearance: model.profile.appearance, hotDay: model.isHotDay).chromeOnDark > 0.5 ? nil : .light
    }

    var body: some View {
        @Bindable var model = model
        TabView(selection: $model.selectedTab) {
            Tab("Today", systemImage: "drop.fill", value: AppTab.today) { TodayView().toolbarColorScheme(sceneBar, for: .tabBar) }
            Tab("Insights", systemImage: "chart.bar.fill", value: AppTab.insights) { InsightsView() }
            Tab("Reef", systemImage: "fish.fill", value: AppTab.reef) { ReefView().toolbarColorScheme(sceneBar, for: .tabBar) }
            Tab("You", systemImage: "person.fill", value: AppTab.you) { YouView() }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        // Under the flood the tabs are covered: VoiceOver and UI tests read only the flood.
        .accessibilityHidden(model.celebration != nil)
        // M-02: one soft thud, heavier for bigger drinks (7.4).
        .sensoryFeedback(trigger: model.logCount) { _, _ in
            .impact(flexibility: .soft, intensity: logHapticIntensity(ml: model.todayEntries.last?.volumeML ?? 250))
        }
        .overlay(alignment: .bottom) { ToastHost() }
        // M-07: the flood rises from Today's own water, so it is an overlay with no presentation slide (7.3).
        .overlay {
            if let celebration = model.celebration {
                GoalReachedView(celebration: celebration).transition(.identity)
            }
        }
        .overlay(alignment: .top) {
            if model.storageIsTemporary {
                Text("Storage did not open. Drinks you log now are not kept after Sip closes.")
                    .font(SipFont.footnote).foregroundStyle(SipColor.textPrimary)
                    .padding(SipSpace.m)
                    .background(SipColor.surfaceRaised, in: .rect(cornerRadius: 14))
                    .padding(.horizontal, SipSpace.margin)
            }
        }
    }
}

/// Post-log toast with Undo for 10 seconds (04b). The Today tab shows it itself, above the next-sip card (S0204) or
/// over its pushed pages; the other tabs show it here, above the tab bar. The 10 s timer runs here either way.
struct ToastHost: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if let toast = model.toast {
                if model.selectedTab != .today {
                    UndoToast(toast: toast)
                        .padding(.horizontal, SipSpace.margin)
                        .padding(.bottom, 70)
                        .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                }
                Color.clear.frame(width: 0, height: 0)
                    .task(id: toast.id) {
                        guard !Gallery.holdsToast else { return }
                        try? await Task.sleep(for: .seconds(10))
                        withAnimation(SipMotion.tap) { if model.toast?.id == toast.id { model.toast = nil } }
                    }
            }
        }
        .animation(SipMotion.tap, value: model.toast)
    }
}

/// The toast itself: "+250 ml" over what joined the reef, with Undo. A fish tile when a fish joined, else a drop.
struct UndoToast: View {
    let toast: Toast
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // The model writes "+250 ml · A Blue Tang joined your reef"; the pack sets the two parts on two lines.
        let parts = toast.message.components(separatedBy: " · ")
        // At accessibility sizes Undo goes under the words, and the tile gives them its room.
        let large = typeSize.isAccessibilitySize
        let layout = large ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(spacing: SipSpace.m))
        layout {
            if !large {
                IconTile(symbol: parts.count > 1 ? "fish.fill" : "drop.fill", accent: SipColor.action, size: SipSize.iconTileSmall)
            }
            VStack(alignment: .leading, spacing: 0) {
                Text(parts[0]).sipText(.rowTitleSmall).foregroundStyle(SipColor.ink)
                if parts.count > 1 {
                    Text(parts.dropFirst().joined(separator: " · ")).sipText(.caption).foregroundStyle(SipColor.textSecondary)
                }
            }
            if !large { Spacer(minLength: 0) }
            if let id = toast.entryID {
                Button { withAnimation(SipMotion.tap) { model.undo(id) } } label: {
                    Text("Undo").sipText(.button).foregroundStyle(SipColor.action).minTapTarget()
                }
                    .accessibilityIdentifier("04b.undo")
            }
        }
        .frame(maxWidth: large ? .infinity : nil, alignment: .leading)
        .padding(.horizontal, large ? SipSpace.l : SipSpace.s).padding(.vertical, large ? SipSpace.s : SipSpace.xs)
        // glass.lightSolid: ink text passes 4.5:1 over anything behind it (F-03).
        .sipGlass(.lightSolid, in: large ? AnyShape(.rect(cornerRadius: SipRadius.card)) : AnyShape(.capsule))
        .environment(\.colorScheme, .light)
        .accessibilityElement(children: .combine)
    }
}
