//
//  POPOSDirectionsHelper.swift
//  SF POPOS
//
//  Shared directions / map-app selection logic.
//

import UIKit
import POPOSShared

enum POPOSDirectionsAction {
    case opened
    case showMapChoiceAlert
}

enum POPOSDirectionsHelper {
    private static let mapPreferenceKey = "defaultMapPreference"

    static var mapPreference: MapPreference {
        let raw = UserDefaults.standard.string(forKey: mapPreferenceKey) ?? MapPreference.askEveryTime.rawValue
        return MapPreference(rawValue: raw) ?? .askEveryTime
    }

    static func handleDirections(for location: POPOSLocation) -> POPOSDirectionsAction {
        switch mapPreference {
        case .appleMaps:
            openAppleMaps(for: location)
            return .opened
        case .googleMaps:
            openGoogleMaps(for: location)
            return .opened
        case .askEveryTime:
            return .showMapChoiceAlert
        }
    }

    static func openAppleMaps(for location: POPOSLocation) {
        guard let url = appleMapsURL(for: location) else { return }
        UIApplication.shared.open(url)
    }

    static func openGoogleMaps(for location: POPOSLocation) {
        guard let url = googleMapsURL(for: location) else { return }
        if UIApplication.shared.canOpenURL(url) {
            UIApplication.shared.open(url)
        } else if let webURL = googleMapsWebURL(for: location) {
            UIApplication.shared.open(webURL)
        }
    }

    private static func appleMapsURL(for location: POPOSLocation) -> URL? {
        if let lat = location.latitude, let lon = location.longitude {
            return URL(string: "http://maps.apple.com/?daddr=\(lat),\(lon)")
        }
        let address = location.address.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        return URL(string: "http://maps.apple.com/?q=\(address)")
    }

    private static func googleMapsURL(for location: POPOSLocation) -> URL? {
        if let lat = location.latitude, let lon = location.longitude {
            return URL(string: "comgooglemaps://?daddr=\(lat),\(lon)&directionsmode=walking")
        }
        let address = location.address.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        return URL(string: "comgooglemaps://?daddr=\(address)&directionsmode=walking")
    }

    private static func googleMapsWebURL(for location: POPOSLocation) -> URL? {
        if let lat = location.latitude, let lon = location.longitude {
            return URL(string: "https://www.google.com/maps/dir/?api=1&destination=\(lat),\(lon)")
        }
        let address = location.address.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        return URL(string: "https://www.google.com/maps/dir/?api=1&destination=\(address)")
    }
}
