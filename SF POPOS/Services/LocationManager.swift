//
//  LocationManager.swift
//  SF POPOS
//
//  Created by Samuel Snow on 11/15/25.
//  Extracted from ContentView.swift.
//

import SwiftUI
import CoreLocation

// Location Manager for user location
class LocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    @Published var location: CLLocation?
    @Published var authorizationStatus: CLAuthorizationStatus = .notDetermined
    
    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        authorizationStatus = manager.authorizationStatus
    }
    
    func requestLocationPermission() {
        manager.requestWhenInUseAuthorization()
    }
    
    func requestLocation() {
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            manager.requestLocation()
        case .denied, .restricted:
            // Permission denied - user needs to enable in Settings
            break
        @unknown default:
            break
        }
    }
    
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorizationStatus = manager.authorizationStatus
        if authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways {
            manager.requestLocation()
        }
    }
    
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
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
    
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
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
