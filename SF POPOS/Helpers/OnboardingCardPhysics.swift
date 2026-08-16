//
//  OnboardingCardPhysics.swift
//  SF POPOS
//
//  A tiny 2D rigid body playground for the onboarding artwork: cards fall under
//  gravity, bounce off the walls of their container and can be flicked around.
//

import SwiftUI
import UIKit

struct OnboardingPhysicsBody: Identifiable {
    enum Shape {
        case rectangle
        case circle
    }

    let id: Int
    var shape: Shape
    var size: CGSize
    var position: CGPoint
    var velocity: CGVector
    var rotation: Double
    var spin: Double
    var restRotation: Double
    var isHeld: Bool
    var isGrounded: Bool
}

struct OnboardingPhysicsSeed {
    var size: CGSize
    var shape: OnboardingPhysicsBody.Shape = .rectangle
    /// Start point as a 0...1 fraction of the field so the layout adapts to any device size.
    var dropPoint: CGPoint
    var rotation: Double = 0
    var restRotation: Double = 0
}

final class OnboardingPhysicsEngine: NSObject, ObservableObject {
    @Published private(set) var bodies: [OnboardingPhysicsBody] = []

    /// Called with a 0...1 strength when a body lands hard enough to be worth a haptic tap.
    var onImpact: ((CGFloat) -> Void)?

    private var bounds: CGSize = .zero
    private var displayLink: CADisplayLink?
    private var lastFrameTime: CFTimeInterval = 0
    private var idleFrames = 0
    private var framesSinceInteraction = 0
    private var heldBodyID: Int?
    private var lastDragPoint: CGPoint = .zero
    private var lastDragTime: CFTimeInterval = 0
    private var lastImpactTime: CFTimeInterval = 0

    private let gravity: CGFloat = 2400
    private let wallRestitution: CGFloat = 0.5
    private let floorRestitution: CGFloat = 0.42
    private let contactRestitution: CGFloat = 0.25
    private let airDrag: CGFloat = 0.35
    private let floorFriction: CGFloat = 0.84
    private let maxThrowSpeed: CGFloat = 3200

    deinit {
        displayLink?.invalidate()
    }

    // MARK: - Setup

    func configure(bounds newBounds: CGSize, seeds: [OnboardingPhysicsSeed]) {
        guard newBounds.width > 1, newBounds.height > 1 else { return }

        let needsSeeding = bodies.count != seeds.count
        let boundsChanged = abs(newBounds.width - bounds.width) > 0.5 || abs(newBounds.height - bounds.height) > 0.5
        bounds = newBounds

        if needsSeeding {
            bodies = seeds.enumerated().map { index, seed in
                OnboardingPhysicsBody(
                    id: index,
                    shape: seed.shape,
                    size: seed.size,
                    position: CGPoint(
                        x: seed.dropPoint.x * newBounds.width,
                        y: seed.dropPoint.y * newBounds.height
                    ),
                    velocity: CGVector(dx: 0, dy: 0),
                    rotation: seed.rotation,
                    spin: 0,
                    restRotation: seed.restRotation,
                    isHeld: false,
                    isGrounded: false
                )
            }
        } else if boundsChanged {
            for index in bodies.indices {
                bodies[index].size = seeds[index].size
            }
            resolveWalls()
        }

        resume()
    }

    func resume() {
        guard displayLink == nil, !bodies.isEmpty, bounds.width > 1 else { return }
        idleFrames = 0
        framesSinceInteraction = 0
        lastFrameTime = 0
        let link = CADisplayLink(target: self, selector: #selector(handleFrame(_:)))
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    func pause() {
        displayLink?.invalidate()
        displayLink = nil
    }

    // MARK: - Interaction

    func beginDrag(bodyID: Int, at point: CGPoint) {
        guard let index = bodies.firstIndex(where: { $0.id == bodyID }) else { return }
        heldBodyID = bodyID
        bodies[index].isHeld = true
        bodies[index].velocity = CGVector(dx: 0, dy: 0)
        lastDragPoint = point
        lastDragTime = CACurrentMediaTime()
        resume()
    }

    func updateDrag(to point: CGPoint) {
        guard let bodyID = heldBodyID,
              let index = bodies.firstIndex(where: { $0.id == bodyID }) else { return }

        let now = CACurrentMediaTime()
        let elapsed = max(now - lastDragTime, 1.0 / 240.0)
        let sample = CGVector(
            dx: (point.x - lastDragPoint.x) / CGFloat(elapsed),
            dy: (point.y - lastDragPoint.y) / CGFloat(elapsed)
        )

        // Smooth the samples so a single jittery touch report can't launch the card.
        bodies[index].velocity = CGVector(
            dx: bodies[index].velocity.dx * 0.55 + sample.dx * 0.45,
            dy: bodies[index].velocity.dy * 0.55 + sample.dy * 0.45
        )
        bodies[index].position = point
        lastDragPoint = point
        lastDragTime = now
        framesSinceInteraction = 0
        resolveWalls()
    }

    func endDrag() {
        guard let bodyID = heldBodyID,
              let index = bodies.firstIndex(where: { $0.id == bodyID }) else { return }

        heldBodyID = nil
        bodies[index].isHeld = false

        let velocity = bodies[index].velocity
        let speed = max(hypot(velocity.dx, velocity.dy), 0.001)
        if speed > maxThrowSpeed {
            let scale = maxThrowSpeed / speed
            bodies[index].velocity = CGVector(dx: velocity.dx * scale, dy: velocity.dy * scale)
        }
        bodies[index].spin += Double(bodies[index].velocity.dx) * 0.04
        resume()
    }

    // MARK: - Simulation

    @objc private func handleFrame(_ link: CADisplayLink) {
        guard lastFrameTime > 0 else {
            lastFrameTime = link.timestamp
            return
        }

        let delta = min(CGFloat(link.timestamp - lastFrameTime), 1.0 / 30.0)
        lastFrameTime = link.timestamp
        step(delta)

        framesSinceInteraction += 1
        if isAtRest {
            idleFrames += 1
        } else {
            idleFrames = 0
        }

        // Park the simulation once everything has settled (or after a long idle stretch).
        if idleFrames > 24 || framesSinceInteraction > 1200 {
            settle()
            pause()
        }
    }

    private func step(_ delta: CGFloat) {
        let drag = max(0, 1 - airDrag * delta)

        for index in bodies.indices where !bodies[index].isHeld {
            var body = bodies[index]

            body.velocity.dy += gravity * delta
            body.velocity.dx *= drag
            body.velocity.dy *= drag
            body.position.x += body.velocity.dx * delta
            body.position.y += body.velocity.dy * delta
            body.rotation += body.spin * delta
            body.spin *= max(0, 1 - 2.4 * delta)

            if body.isGrounded {
                // Gentle righting torque so a resting card lies back down at its display angle.
                body.spin += (body.restRotation - body.rotation) * 14 * Double(delta)
                body.spin *= 0.88
            }

            bodies[index] = body
        }

        resolveWalls()
        resolveContacts()
    }

    private func resolveWalls() {
        for index in bodies.indices {
            var body = bodies[index]
            let extents = halfExtents(of: body)

            if extents.width * 2 >= bounds.width {
                body.position.x = bounds.width / 2
            } else if body.position.x < extents.width {
                body.position.x = extents.width
                if !body.isHeld, body.velocity.dx < 0 {
                    reportImpact(speed: abs(body.velocity.dx))
                    body.velocity.dx = -body.velocity.dx * wallRestitution
                    body.spin += Double(body.velocity.dy) * 0.05
                }
            } else if body.position.x > bounds.width - extents.width {
                body.position.x = bounds.width - extents.width
                if !body.isHeld, body.velocity.dx > 0 {
                    reportImpact(speed: abs(body.velocity.dx))
                    body.velocity.dx = -body.velocity.dx * wallRestitution
                    body.spin -= Double(body.velocity.dy) * 0.05
                }
            }

            body.isGrounded = false

            if extents.height * 2 >= bounds.height {
                body.position.y = bounds.height / 2
            } else if body.position.y < extents.height {
                body.position.y = extents.height
                if !body.isHeld, body.velocity.dy < 0 {
                    reportImpact(speed: abs(body.velocity.dy))
                    body.velocity.dy = -body.velocity.dy * wallRestitution
                }
            } else if body.position.y > bounds.height - extents.height {
                body.position.y = bounds.height - extents.height
                body.isGrounded = !body.isHeld
                if !body.isHeld, body.velocity.dy > 0 {
                    reportImpact(speed: body.velocity.dy)
                    body.velocity.dy = body.velocity.dy < 70 ? 0 : -body.velocity.dy * floorRestitution
                    body.velocity.dx *= floorFriction
                    body.spin *= -0.3
                }
            }

            bodies[index] = body
        }
    }

    private func resolveContacts() {
        guard bodies.count > 1 else { return }

        for first in bodies.indices {
            for second in bodies.indices where second > first {
                let a = bodies[first]
                let b = bodies[second]
                guard !a.isHeld || !b.isHeld else { continue }

                let aExtents = halfExtents(of: a)
                let bExtents = halfExtents(of: b)
                let deltaX = b.position.x - a.position.x
                let deltaY = b.position.y - a.position.y
                let overlapX = (aExtents.width + bExtents.width) - abs(deltaX)
                let overlapY = (aExtents.height + bExtents.height) - abs(deltaY)
                guard overlapX > 0, overlapY > 0 else { continue }

                let alongX = overlapX < overlapY
                let overlap = alongX ? overlapX : overlapY
                let axisDelta = alongX ? deltaX : deltaY
                let direction: CGFloat = axisDelta >= 0 ? 1 : -1

                let aShare: CGFloat = a.isHeld ? 0 : (b.isHeld ? 1 : 0.5)
                let bShare: CGFloat = 1 - aShare

                if alongX {
                    bodies[first].position.x -= direction * overlap * aShare
                    bodies[second].position.x += direction * overlap * bShare
                } else {
                    bodies[first].position.y -= direction * overlap * aShare
                    bodies[second].position.y += direction * overlap * bShare
                }

                let aVelocity = alongX ? a.velocity.dx : a.velocity.dy
                let bVelocity = alongX ? b.velocity.dx : b.velocity.dy
                let approach = (bVelocity - aVelocity) * direction
                guard approach < 0 else { continue }

                let impulse = -approach * (1 + contactRestitution) / 2
                if alongX {
                    if !a.isHeld { bodies[first].velocity.dx -= impulse * direction }
                    if !b.isHeld { bodies[second].velocity.dx += impulse * direction }
                } else {
                    if !a.isHeld { bodies[first].velocity.dy -= impulse * direction }
                    if !b.isHeld { bodies[second].velocity.dy += impulse * direction }
                    // Landing on top of another card counts as ground contact so it stops jittering.
                    if direction > 0, !a.isHeld { bodies[first].isGrounded = true }
                    if direction < 0, !b.isHeld { bodies[second].isGrounded = true }
                }

                reportImpact(speed: abs(approach))
            }
        }
    }

    private var isAtRest: Bool {
        guard heldBodyID == nil else { return false }
        return bodies.allSatisfy { body in
            hypot(body.velocity.dx, body.velocity.dy) < 8
                && abs(body.spin) < 4
                && abs(body.rotation - body.restRotation) < 0.5
        }
    }

    private func settle() {
        for index in bodies.indices where !bodies[index].isHeld {
            bodies[index].velocity = CGVector(dx: 0, dy: 0)
            bodies[index].spin = 0
            bodies[index].rotation = bodies[index].restRotation
        }
    }

    private func halfExtents(of body: OnboardingPhysicsBody) -> CGSize {
        switch body.shape {
        case .circle:
            return CGSize(width: body.size.width / 2, height: body.size.height / 2)
        case .rectangle:
            let radians = body.rotation * .pi / 180
            let cosine = abs(cos(radians))
            let sine = abs(sin(radians))
            return CGSize(
                width: (body.size.width * cosine + body.size.height * sine) / 2,
                height: (body.size.width * sine + body.size.height * cosine) / 2
            )
        }
    }

    private func reportImpact(speed: CGFloat) {
        guard let onImpact, speed > 850 else { return }
        let now = CACurrentMediaTime()
        guard now - lastImpactTime > 0.12 else { return }
        lastImpactTime = now
        onImpact(min(speed / 2600, 1))
    }
}

struct OnboardingPhysicsField<Content: View>: View {
    /// Seeds are derived from the field size so card sizes scale with the available space.
    let seeds: (CGSize) -> [OnboardingPhysicsSeed]
    @ViewBuilder let content: (Int) -> Content

    @StateObject private var engine = OnboardingPhysicsEngine()
    @State private var dragOrigins: [Int: CGPoint] = [:]

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                ForEach(engine.bodies) { body in
                    content(body.id)
                        .frame(width: body.size.width, height: body.size.height)
                        .rotationEffect(.degrees(body.rotation))
                        .scaleEffect(body.isHeld ? 1.04 : 1)
                        .shadow(
                            color: .black.opacity(body.isHeld ? 0.22 : 0),
                            radius: body.isHeld ? 22 : 0,
                            y: body.isHeld ? 14 : 0
                        )
                        .position(body.position)
                        .zIndex(body.isHeld ? 100 : Double(body.id))
                        .gesture(dragGesture(for: body))
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .onAppear {
                engine.onImpact = { intensity in
                    UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: intensity)
                }
                engine.configure(bounds: proxy.size, seeds: seeds(proxy.size))
            }
            .onChange(of: proxy.size) { _, newSize in
                engine.configure(bounds: newSize, seeds: seeds(newSize))
            }
            .onDisappear { engine.pause() }
        }
    }

    private func dragGesture(for body: OnboardingPhysicsBody) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let origin: CGPoint
                if let existing = dragOrigins[body.id] {
                    origin = existing
                } else {
                    origin = body.position
                    dragOrigins[body.id] = origin
                    engine.beginDrag(bodyID: body.id, at: origin)
                }

                engine.updateDrag(
                    to: CGPoint(
                        x: origin.x + value.translation.width,
                        y: origin.y + value.translation.height
                    )
                )
            }
            .onEnded { _ in
                dragOrigins[body.id] = nil
                engine.endDrag()
            }
    }
}
