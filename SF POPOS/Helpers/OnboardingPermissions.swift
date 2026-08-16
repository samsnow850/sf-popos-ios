//
//  OnboardingPermissions.swift
//  SF POPOS
//
//  Asks for location and notification access at the end of onboarding, where the
//  user has enough context to say yes, and one dialog at a time.
//

import CoreLocation
import Foundation
import UIKit
import UserNotifications

final class OnboardingPermissionsCoordinator: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let locationManager = CLLocationManager()
    private var locationCompletion: (() -> Void)?

    /// Location comes first because it powers the nearby list and the map.
    func requestOnboardingPermissions(completion: @escaping () -> Void) {
        requestLocation { [weak self] in
            guard let self else {
                completion()
                return
            }
            // Short gap so the notification dialog doesn't collide with the location one dismissing.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                self.requestNotifications(completion: completion)
            }
        }
    }

    private func requestLocation(completion: @escaping () -> Void) {
        guard locationManager.authorizationStatus == .notDetermined else {
            completion()
            return
        }

        locationCompletion = completion
        locationManager.delegate = self
        locationManager.requestWhenInUseAuthorization()

        // Safety net: never trap the user on onboarding if the answer never arrives.
        DispatchQueue.main.asyncAfter(deadline: .now() + 20) { [weak self] in
            self?.finishLocationRequest()
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard manager.authorizationStatus != .notDetermined else { return }
        finishLocationRequest()
    }

    private func finishLocationRequest() {
        guard let completion = locationCompletion else { return }
        locationCompletion = nil
        completion()
    }

    private func requestNotifications(completion: @escaping () -> Void) {
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            guard settings.authorizationStatus == .notDetermined else {
                DispatchQueue.main.async { completion() }
                return
            }

            center.requestAuthorization(options: [.alert, .badge, .sound]) { granted, _ in
                DispatchQueue.main.async {
                    if granted {
                        UIApplication.shared.registerForRemoteNotifications()
                    }
                    completion()
                }
            }
        }
    }
}
