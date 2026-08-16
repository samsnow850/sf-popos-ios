//
//  POPOSNetworkMonitor.swift
//  SF POPOS
//
//  Connection state for the offline photo download: whether there is a network at all, and
//  whether it is one the user probably does not want a few hundred megabytes sent over.
//

import Foundation
import Network

@MainActor
final class POPOSNetworkMonitor: ObservableObject {
    static let shared = POPOSNetworkMonitor()

    /// Starts as `true` so nothing is blocked during the moment before the first path update.
    @Published private(set) var isConnected = true
    /// Cellular or a personal hotspot.
    @Published private(set) var isExpensive = false
    /// Low Data Mode, or a network the system considers constrained.
    @Published private(set) var isConstrained = false
    @Published private(set) var isOnWiFi = true

    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "com.sfpopos.networkMonitor")
    private var isStarted = false

    private init() {}

    func start() {
        guard !isStarted else { return }
        isStarted = true

        monitor.pathUpdateHandler = { [weak self] path in
            let connected = path.status == .satisfied
            let expensive = path.isExpensive
            let constrained = path.isConstrained
            let wifi = path.usesInterfaceType(.wifi) || path.usesInterfaceType(.wiredEthernet)

            Task { @MainActor [weak self] in
                guard let self else { return }
                self.isConnected = connected
                self.isExpensive = expensive
                self.isConstrained = constrained
                self.isOnWiFi = wifi
            }
        }
        monitor.start(queue: queue)
    }

    /// True when a large download should be held back because the user asked to stay on Wi-Fi.
    func shouldDeferLargeDownload(restrictedToWiFi: Bool) -> Bool {
        guard restrictedToWiFi else { return false }
        return !isOnWiFi || isExpensive
    }
}
