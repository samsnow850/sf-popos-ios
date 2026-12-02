//
//  POPOSMapLibreView.swift
//  SF POPOS
//
//  3.5: the Map tab is drawn by MapLibre Native over OpenFreeMap vector tiles (OpenStreetMap data), using the
//  same styles as the Expo app (`popos-map-style-{light,dark,satellite}.json`, generated from `map-style.ts`).
//  Pins are GPU-rendered style layers: green teardrops for open places, red for closed, compact dots when zoomed out.
//

import CoreLocation
import MapKit
import MapLibre
import SwiftUI
import UIKit

// MARK: - Model

enum POPOSMapType: String, CaseIterable, Identifiable {
    case standard
    case satellite

    var id: String { rawValue }
}

struct POPOSMapPin: Equatable {
    let id: UUID
    let coordinate: CLLocationCoordinate2D
    let isOpen: Bool
    let name: String

    static func == (lhs: POPOSMapPin, rhs: POPOSMapPin) -> Bool {
        lhs.id == rhs.id && lhs.isOpen == rhs.isOpen
            && lhs.coordinate.latitude == rhs.coordinate.latitude
            && lhs.coordinate.longitude == rhs.coordinate.longitude
    }
}

/// One-shot camera instruction. `id` makes each command distinct so SwiftUI re-applies it exactly once.
struct POPOSMapCommand: Equatable {
    enum Kind {
        case focus(CLLocationCoordinate2D, zoom: Double)
        case fit(MKCoordinateRegion)
        case zoomBy(Double)
        case showUser
    }

    let id = UUID()
    let kind: Kind

    static func == (lhs: POPOSMapCommand, rhs: POPOSMapCommand) -> Bool { lhs.id == rhs.id }
}

// MARK: - Pin artwork

private enum POPOSPinArtwork {
    static let openColor = UIColor(red: 22 / 255, green: 163 / 255, blue: 74 / 255, alpha: 1)
    static let closedColor = UIColor(red: 239 / 255, green: 68 / 255, blue: 68 / 255, alpha: 1)

    /// Teardrop pin matching the web/Expo pins: colored body, white border, white center dot.
    static func image(color: UIColor, scale: CGFloat) -> UIImage {
        let size = CGSize(width: 30 * scale, height: 38 * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { context in
            let cg = context.cgContext
            let border = 2 * scale
            let radius = size.width / 2 - border - 1 * scale
            let center = CGPoint(x: size.width / 2, y: radius + border + 1 * scale)
            let tip = CGPoint(x: size.width / 2, y: size.height - 1 * scale)

            // One teardrop path: tip -> tangent on the circle -> around the top -> tangent -> tip.
            let distance = tip.y - center.y
            let theta = acos(radius / distance)
            let left = CGPoint(x: center.x + radius * cos(.pi / 2 + theta), y: center.y + radius * sin(.pi / 2 + theta))
            let drop = UIBezierPath()
            drop.move(to: tip)
            drop.addLine(to: left)
            drop.addArc(withCenter: center, radius: radius, startAngle: .pi / 2 + theta, endAngle: .pi / 2 - theta, clockwise: true)
            drop.close()
            drop.lineJoinStyle = .round
            drop.lineWidth = border

            cg.saveGState()
            cg.setShadow(offset: CGSize(width: 0, height: 1.5 * scale), blur: 3 * scale, color: UIColor.black.withAlphaComponent(0.35).cgColor)
            color.setFill()
            drop.fill()
            cg.restoreGState()

            UIColor.white.setStroke()
            drop.stroke()
            color.setFill()
            drop.fill()
            UIColor.white.setStroke()
            drop.stroke()

            UIColor.white.setFill()
            UIBezierPath(arcCenter: center, radius: radius * 0.42, startAngle: 0, endAngle: .pi * 2, clockwise: true).fill()
        }
    }
}

// MARK: - SwiftUI wrapper

struct POPOSMapLibreView: UIViewRepresentable {
    static let compactZoomThreshold: Double = 14.4
    static let sanFrancisco = CLLocationCoordinate2D(latitude: 37.7879, longitude: -122.4005)

    var pins: [POPOSMapPin]
    var selectedID: UUID?
    var mapType: POPOSMapType
    var isDark: Bool
    var showsUserLocation: Bool
    var bottomInset: CGFloat
    var initialRegion: MKCoordinateRegion
    var command: POPOSMapCommand?
    var onSelect: (UUID) -> Void
    var onRegionChange: (MKCoordinateRegion) -> Void
    var detailZoom: Double? = nil

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> MLNMapView {
        let mapView = MLNMapView(frame: .zero, styleURL: Self.styleURL(type: mapType, dark: isDark))
        mapView.delegate = context.coordinator
        mapView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        mapView.automaticallyAdjustsContentInset = false
        mapView.minimumZoomLevel = 9
        mapView.maximumZoomLevel = 19
        mapView.compassView.isHidden = detailZoom != nil
        mapView.logoView.isHidden = true
        mapView.attributionButton.tintColor = isDark ? .white : .darkGray
        mapView.showsUserLocation = showsUserLocation
        mapView.isRotateEnabled = detailZoom == nil
        mapView.isPitchEnabled = false

        if let detailZoom {
            mapView.setCenter(initialRegion.center, zoomLevel: detailZoom, animated: false)
        } else {
            mapView.setCenter(Self.sanFrancisco, zoomLevel: 13, animated: false)
        }

        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
        for recognizer in mapView.gestureRecognizers ?? [] {
            if let doubleTap = recognizer as? UITapGestureRecognizer, doubleTap.numberOfTapsRequired == 2 {
                tap.require(toFail: doubleTap)
            }
        }
        mapView.addGestureRecognizer(tap)

        context.coordinator.mapView = mapView
        context.coordinator.styleKey = Self.styleKey(type: mapType, dark: isDark)
        return mapView
    }

    func updateUIView(_ mapView: MLNMapView, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self

        let key = Self.styleKey(type: mapType, dark: isDark)
        if coordinator.styleKey != key {
            coordinator.styleKey = key
            coordinator.styleLoaded = false
            mapView.styleURL = Self.styleURL(type: mapType, dark: isDark)
            mapView.attributionButton.tintColor = isDark || mapType == .satellite ? .white : .darkGray
        }

        if mapView.showsUserLocation != showsUserLocation {
            mapView.showsUserLocation = showsUserLocation
        }

        let inset = UIEdgeInsets(top: 0, left: 0, bottom: bottomInset, right: 0)
        if mapView.contentInset != inset {
            mapView.setContentInset(inset, animated: false, completionHandler: nil)
        }

        coordinator.applyInitialRegionIfNeeded(mapView)
        coordinator.syncPins()

        if let command, command.id != coordinator.lastCommandID {
            coordinator.lastCommandID = command.id
            coordinator.run(command)
        }
    }

    // MARK: Styles

    static func styleKey(type: POPOSMapType, dark: Bool) -> String {
        type == .satellite ? "satellite" : (dark ? "dark" : "light")
    }

    static func styleURL(type: POPOSMapType, dark: Bool) -> URL {
        let name = "popos-map-style-\(styleKey(type: type, dark: dark))"
        return Bundle.main.url(forResource: name, withExtension: "json")
            ?? Bundle.main.url(forResource: name, withExtension: "json", subdirectory: "Features/Map/Styles")
            ?? URL(string: "https://tiles.openfreemap.org/styles/liberty")!
    }

    // MARK: Coordinator

    final class Coordinator: NSObject, MLNMapViewDelegate {
        var parent: POPOSMapLibreView
        weak var mapView: MLNMapView?
        var styleKey = ""
        var styleLoaded = false
        var lastCommandID: UUID?
        private var didApplyInitialRegion = false
        private var source: MLNShapeSource?
        private var lastPins: [POPOSMapPin] = []
        private var lastSelected: UUID?

        private let layerIDs = ["popos-dots-open", "popos-dots-closed", "popos-pins", "popos-pin-selected"]

        init(_ parent: POPOSMapLibreView) { self.parent = parent }

        static func bounds(for region: MKCoordinateRegion) -> MLNCoordinateBounds {
            MLNCoordinateBounds(
                sw: CLLocationCoordinate2D(latitude: region.center.latitude - region.span.latitudeDelta / 2,
                                           longitude: region.center.longitude - region.span.longitudeDelta / 2),
                ne: CLLocationCoordinate2D(latitude: region.center.latitude + region.span.latitudeDelta / 2,
                                           longitude: region.center.longitude + region.span.longitudeDelta / 2)
            )
        }

        /// Fits the whole catalog once the view has a real size (fitting a zero-sized view picks the wrong zoom).
        func applyInitialRegionIfNeeded(_ mapView: MLNMapView) {
            guard !didApplyInitialRegion, mapView.bounds.width > 10, mapView.bounds.height > 10 else { return }
            didApplyInitialRegion = true
            if let zoom = parent.detailZoom {
                mapView.setCenter(parent.initialRegion.center, zoomLevel: zoom, animated: false)
                return
            }
            let inset = UIEdgeInsets(top: 70, left: 24, bottom: 24, right: 24)
            mapView.setVisibleCoordinateBounds(Self.bounds(for: parent.initialRegion), edgePadding: inset, animated: false, completionHandler: nil)
        }

        // MARK: Style / layers

        func mapView(_ mapView: MLNMapView, didFinishLoading style: MLNStyle) {
            styleLoaded = true
            applyInitialRegionIfNeeded(mapView)
            installLayers(in: style)
            syncPins(force: true)
        }

        private func installLayers(in style: MLNStyle) {
            style.setImage(POPOSPinArtwork.image(color: POPOSPinArtwork.openColor, scale: 1), forName: "pin-open")
            style.setImage(POPOSPinArtwork.image(color: POPOSPinArtwork.closedColor, scale: 1), forName: "pin-closed")

            let source = MLNShapeSource(identifier: "popos-pins-source", shape: nil, options: nil)
            style.addSource(source)
            self.source = source

            func dots(_ id: String, open: Bool, color: UIColor) -> MLNCircleStyleLayer {
                let layer = MLNCircleStyleLayer(identifier: id, source: source)
                layer.predicate = NSPredicate(format: "open == %@ AND selected == NO", NSNumber(value: open))
                layer.maximumZoomLevel = Float(POPOSMapLibreView.compactZoomThreshold)
                layer.circleRadius = NSExpression(forConstantValue: 7)
                layer.circleColor = NSExpression(forConstantValue: color)
                layer.circleStrokeColor = NSExpression(forConstantValue: UIColor.white)
                layer.circleStrokeWidth = NSExpression(forConstantValue: 2)
                return layer
            }

            func pinLayer(_ id: String, selected: Bool) -> MLNSymbolStyleLayer {
                let layer = MLNSymbolStyleLayer(identifier: id, source: source)
                layer.predicate = NSPredicate(format: "selected == %@", NSNumber(value: selected))
                if !selected { layer.minimumZoomLevel = Float(POPOSMapLibreView.compactZoomThreshold) }
                layer.iconImageName = NSExpression(forKeyPath: "icon")
                layer.iconAllowsOverlap = NSExpression(forConstantValue: true)
                layer.iconIgnoresPlacement = NSExpression(forConstantValue: true)
                layer.iconAnchor = NSExpression(forConstantValue: NSValue(mlnIconAnchor: .bottom))
                layer.iconScale = NSExpression(forConstantValue: selected ? 1.18 : 1.0)
                return layer
            }

            // Draw above the labels so pins are never hidden.
            style.addLayer(dots("popos-dots-open", open: true, color: POPOSPinArtwork.openColor))
            style.addLayer(dots("popos-dots-closed", open: false, color: POPOSPinArtwork.closedColor))
            style.addLayer(pinLayer("popos-pins", selected: false))
            style.addLayer(pinLayer("popos-pin-selected", selected: true))
        }

        func syncPins(force: Bool = false) {
            guard styleLoaded, let source else { return }
            if !force, lastPins == parent.pins, lastSelected == parent.selectedID { return }
            lastPins = parent.pins
            lastSelected = parent.selectedID

            let features: [MLNPointFeature] = parent.pins.map { pin in
                let feature = MLNPointFeature()
                feature.coordinate = pin.coordinate
                let isSelected = pin.id == parent.selectedID
                feature.attributes = [
                    "id": pin.id.uuidString,
                    "name": pin.name,
                    "open": pin.isOpen,
                    "selected": isSelected,
                    "icon": pin.isOpen ? "pin-open" : "pin-closed"
                ]
                return feature
            }
            source.shape = MLNShapeCollectionFeature(shapes: features)
        }

        // MARK: Interaction

        @objc func handleTap(_ gesture: UITapGestureRecognizer) {
            guard let mapView, gesture.state == .ended else { return }
            let point = gesture.location(in: mapView)
            // A forgiving hit area (finger-sized) around the tap; pins are anchored at their tip.
            let rect = CGRect(x: point.x - 22, y: point.y - 36, width: 44, height: 56)
            let features = mapView.visibleFeatures(in: rect, styleLayerIdentifiers: Set(layerIDs))
            let target = features.compactMap { feature -> (UUID, CGFloat)? in
                guard let raw = feature.attribute(forKey: "id") as? String, let id = UUID(uuidString: raw) else { return nil }
                let projected = mapView.convert(feature.coordinate, toPointTo: mapView)
                return (id, hypot(projected.x - point.x, (projected.y - 14) - point.y))
            }.min { $0.1 < $1.1 }
            if let (id, _) = target {
                parent.onSelect(id)
            }
        }

        func run(_ command: POPOSMapCommand) {
            guard let mapView else { return }
            switch command.kind {
            case let .focus(coordinate, zoom):
                mapView.setCenter(coordinate, zoomLevel: max(zoom, min(mapView.zoomLevel, 19)), animated: true)
            case let .fit(region):
                mapView.setVisibleCoordinateBounds(Self.bounds(for: region), edgePadding: .zero, animated: true, completionHandler: nil)
            case let .zoomBy(delta):
                mapView.setZoomLevel(max(9, min(19, mapView.zoomLevel + delta)), animated: true)
            case .showUser:
                guard mapView.showsUserLocation, let coordinate = mapView.userLocation?.location?.coordinate,
                      CLLocationCoordinate2DIsValid(coordinate) else { return }
                mapView.setCenter(coordinate, zoomLevel: 15, animated: true)
            }
        }

        func mapView(_ mapView: MLNMapView, regionDidChangeAnimated animated: Bool) {
            let bounds = mapView.visibleCoordinateBounds
            let region = MKCoordinateRegion(
                center: CLLocationCoordinate2D(latitude: (bounds.sw.latitude + bounds.ne.latitude) / 2,
                                               longitude: (bounds.sw.longitude + bounds.ne.longitude) / 2),
                span: MKCoordinateSpan(latitudeDelta: abs(bounds.ne.latitude - bounds.sw.latitude),
                                       longitudeDelta: abs(bounds.ne.longitude - bounds.sw.longitude))
            )
            DispatchQueue.main.async { [weak self] in self?.parent.onRegionChange(region) }
        }
    }
}
