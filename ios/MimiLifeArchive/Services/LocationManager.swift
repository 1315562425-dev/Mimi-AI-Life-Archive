import Foundation
import CoreLocation

@MainActor
final class LocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    static let shared = LocationManager()
    private let manager = CLLocationManager()

    @Published var currentLocationName: String = ""
    @Published var latitude: Double?
    @Published var longitude: Double?

    override private init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    func requestCurrentLocation() {
        let status = manager.authorizationStatus
        if status == .notDetermined {
            manager.requestWhenInUseAuthorization()
        } else if status == .authorizedWhenInUse || status == .authorizedAlways {
            manager.requestLocation()
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last else { return }
        let geocoder = CLGeocoder()
        geocoder.reverseGeocodeLocation(loc) { placemarks, _ in
            let name = [placemarks?.first?.locality, placemarks?.first?.subLocality, placemarks?.first?.name]
                .compactMap { $0 }
                .prefix(2)
                .joined(separator: " · ")
            Task { @MainActor in
                self.latitude = loc.coordinate.latitude
                self.longitude = loc.coordinate.longitude
                if !name.isEmpty { self.currentLocationName = name }
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Non-blocking: location is optional
    }
}
