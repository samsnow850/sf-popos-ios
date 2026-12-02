import Foundation
import Combine
import CoreLocation

// Location Manager for user location
public final class LocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    @Published public var location: CLLocation?
    @Published public var authorizationStatus: CLAuthorizationStatus = .notDetermined

    public override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        authorizationStatus = manager.authorizationStatus
    }
    
    public func requestLocationPermission() {
        #if os(iOS) || os(watchOS)
        manager.requestWhenInUseAuthorization()
        #else
        manager.requestAlwaysAuthorization()
        #endif
    }
    
    public func requestLocation() {
        let status = manager.authorizationStatus
        if status == .notDetermined {
            #if os(iOS) || os(watchOS)
            manager.requestWhenInUseAuthorization()
            #else
            manager.requestAlwaysAuthorization()
            #endif
            return
        }
        if Self.isLocationAuthorized(status) {
            manager.requestLocation()
        }
    }

    private static func isLocationAuthorized(_ status: CLAuthorizationStatus) -> Bool {
        #if os(iOS) || os(watchOS)
        status == .authorizedWhenInUse || status == .authorizedAlways
        #elseif os(macOS)
        status == .authorized || status == .authorizedAlways
        #else
        false
        #endif
    }

    public func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorizationStatus = manager.authorizationStatus
        if Self.isLocationAuthorized(authorizationStatus) {
            manager.requestLocation()
        }
    }

    public func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        // Save location to UserDefaults for widget access
        if let location = locations.last {
            let lat = location.coordinate.latitude
            let lon = location.coordinate.longitude
            
            // Save to App Group first, then standard UserDefaults
            if let appGroupDefaults = UserDefaults(suiteName: "group.com.sfpopos.app") {
                appGroupDefaults.set(lat, forKey: "lastKnownLatitude")
                appGroupDefaults.set(lon, forKey: "lastKnownLongitude")
                appGroupDefaults.synchronize()
            }
            
            UserDefaults.standard.set(lat, forKey: "lastKnownLatitude")
            UserDefaults.standard.set(lon, forKey: "lastKnownLongitude")
            UserDefaults.standard.synchronize()
        }
        location = locations.first
    }
    
    public func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Silently handle location errors - don't spam console
        if let clError = error as? CLError {
            switch clError.code {
            case .denied:
                // Permission denied - expected, don't log
                break
            case .locationUnknown:
                // Location unknown - expected in simulator sometimes
                break
            default:
                // Other errors - only log if needed for debugging
                break
            }
        }
    }
}

// Map Annotation
public struct LocationAnnotation: Identifiable {
    public let id: UUID
    public let location: POPOSLocation

    public init(location: POPOSLocation) {
        self.id = UUID()
        self.location = location
    }

    public var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(
            latitude: location.latitude ?? 37.7749,
            longitude: location.longitude ?? -122.4194
        )
    }
}
