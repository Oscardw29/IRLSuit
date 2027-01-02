import IRLSuitCore
import Observation
import UIKit

/// Batería del iPhone y cuánto gasta transmitiendo.
@MainActor @Observable
final class Battery {
    static let shared = Battery()

    /// De 0 a 1.
    private(set) var level = 1.0
    private(set) var isCharging = false
    /// Parte de la batería que se va por hora de directo, aprendida de tus transmisiones.
    private(set) var drain: Double?

    private init() {
        UIDevice.current.isBatteryMonitoringEnabled = true
        drain = UserDefaults.standard.object(forKey: "gastoPorHora") as? Double
        read()
        for name in [UIDevice.batteryLevelDidChangeNotification, UIDevice.batteryStateDidChangeNotification] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.read() }
            }
        }
    }

    var hoursLeft: Double? { isCharging ? nil : BatteryForecast.hours(level: level, drain: drain) }

    func learn(from start: Double, since date: Date) {
        guard let new = BatteryForecast.drain(from: start, to: level, seconds: Date.now.timeIntervalSince(date)) else { return }
        drain = BatteryForecast.average(drain, new)
        UserDefaults.standard.set(drain, forKey: "gastoPorHora")
    }

    private func read() {
        #if targetEnvironment(simulator)
        (level, isCharging, drain) = (0.87, false, 0.24)
        #else
        let now = Double(UIDevice.current.batteryLevel)
        if now >= 0 { level = now }
        isCharging = [.charging, .full].contains(UIDevice.current.batteryState)
        #endif
    }
}
