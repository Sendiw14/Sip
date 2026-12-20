import CoreLocation
import Foundation
import OSLog
import SipCore
import WeatherKit

/// Weather for hot-day goals (11.7). Coarse location only, at most one fetch an hour, no history kept.
/// WeatherKit needs the owner's entitlement (R-07); until it answers, the manual climate setting applies.
@MainActor @Observable
final class WeatherProvider: NSObject, CLLocationManagerDelegate {
    enum Status: Equatable { case off, needsPermission, denied, loading, ready, unavailable(String) }

    private(set) var snapshot: WeatherSnapshot?
    private(set) var status: Status = .off
    private(set) var attributionURL = URL(string: "https://weatherkit.apple.com/legal-attribution.html")!
    private(set) var markURL: URL?
    private let fixture: WeatherSnapshot?
    private let manager = CLLocationManager()
    private var lastFetch: Date?
    private var permissionContinuation: CheckedContinuation<Void, Never>?
    private let log = Logger(subsystem: "com.example.sip", category: "weather")

    init(fixture: WeatherSnapshot?) {
        self.fixture = fixture
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyReduced
        if let fixture { snapshot = fixture; status = .ready }
    }

    var authorization: CLAuthorizationStatus { manager.authorizationStatus }

    func requestPermission() async {
        guard manager.authorizationStatus == .notDetermined else { return }
        await withCheckedContinuation { continuation in
            permissionContinuation = continuation
            manager.requestWhenInUseAuthorization()
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            permissionContinuation?.resume()
            permissionContinuation = nil
        }
    }

    func refresh(enabled: Bool) async {
        if fixture != nil { return }
        guard enabled else { status = .off; return }
        switch manager.authorizationStatus {
        case .notDetermined: status = .needsPermission; return
        case .denied, .restricted: status = .denied; return
        default: break
        }
        if let last = lastFetch, Date().timeIntervalSince(last) < 3_600, snapshot != nil { return }
        var found = manager.location
        if found == nil { found = try? await currentLocation() }
        guard let location = found else {
            status = .unavailable("Location not found yet")
            return
        }
        status = .loading
        do {
            let (hourly, daily) = try await WeatherService.shared.weather(for: location, including: .hourly, .daily)
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = .current
            let today = calendar.startOfDay(for: .now)
            var hours: [Int: Double] = [:]
            for hour in hourly.forecast where calendar.isDate(hour.date, inSameDayAs: today) {
                hours[calendar.component(.hour, from: hour.date)] = hour.temperature.converted(to: .celsius).value
            }
            let day = daily.forecast.first { calendar.isDate($0.date, inSameDayAs: today) }
            let maxC = day?.highTemperature.converted(to: .celsius).value ?? hours.values.max() ?? 20
            let humid = hourly.forecast.first.map { $0.humidity > 0.7 } ?? false
            snapshot = WeatherSnapshot(maxTempC: maxC, hourlyC: hours, humid: humid, condition: day?.condition.description ?? "")
            lastFetch = .now
            status = .ready
            // The forecast widget reads this; it holds temperatures only, never the location.
            SharedStore.defaults.set(try? JSONEncoder().encode(snapshot), forKey: "weatherCache")
            if let attribution = try? await WeatherService.shared.attribution {
                attributionURL = attribution.legalPageURL
                markURL = attribution.combinedMarkLightURL
            }
        } catch {
            log.error("Weather failed: \(error.localizedDescription, privacy: .public)")
            status = .unavailable("Weather did not answer")
        }
    }

    private func currentLocation() async throws -> CLLocation? {
        for try await update in CLLocationUpdate.liveUpdates() {
            if let location = update.location { return location }
        }
        return nil
    }
}
