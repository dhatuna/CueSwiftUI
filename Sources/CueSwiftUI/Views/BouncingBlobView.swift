//
//  BouncingBlobView.swift
//  CueSwiftUI
//
//  Created by Junkyu Jeon on 8/11/25.
//

import Foundation

import SwiftUI

struct CueBouncingBlobsView: View {
    var blobCount: Int = 7
    var minRadius: CGFloat = 26
    var maxRadius: CGFloat = 54
    var selectedScale: CGFloat = 1.8
    var wallBounciness: CGFloat = 0.9
    var friction: CGFloat = 0.995
    var repulsionStrength: CGFloat = 0.85
    var maxSpeed: CGFloat = 220

    @State private var blobs: [CueBlob] = []
    @State private var lastStepTime: CFTimeInterval = CACurrentMediaTime()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation) { timeline in
                let now = timeline.date.timeIntervalSinceReferenceDate
                ZStack {
                    ForEach(blobs) { blob in
                        Circle()
                            .fill(blob.color.gradient)
                            .overlay {
                                Circle().stroke(.white.opacity(0.25), lineWidth: 1)
                            }
                            .frame(width: blob.currentRadius * 2, height: blob.currentRadius * 2)
                            .position(blob.position)
                            .shadow(radius: 8, y: 4)
                            .animation(.easeInOut(duration: 0.28), value: blob.currentRadius)
                            .gesture(
                                TapGesture().onEnded {
                                    select(blob.id)
                                }
                            )
                            .accessibilityLabel(Text("blob"))
                    }
                }
                .contentShape(Rectangle())
                .onChange(of: timeline.date) { _ in
                    step(in: geo.size, now: now)
                }
                .onAppear {
                    if blobs.isEmpty { spawn(in: geo.size) }
                }
                .onChange(of: geo.size) { _ in
                    nudgeIntoBounds(in: geo.size)
                }
            }
            .ignoresSafeArea()
            .background(.white)
        }
    }
}

private struct CueBlob: Identifiable {
    let id = UUID()
    var position: CGPoint
    var velocity: CGVector
    var baseRadius: CGFloat
    var targetScale: CGFloat = 1.0
    var currentRadius: CGFloat
    var color: Color

    mutating func integrate(dt: CGFloat) {
        position.x += velocity.dx * dt
        position.y += velocity.dy * dt
    }

    mutating func clampSpeed(to max: CGFloat) {
        let s = hypot(velocity.dx, velocity.dy)
        if s > max, s > 0 {
            let k = max / s
            velocity.dx *= k
            velocity.dy *= k
        }
    }

    mutating func updateAnimatedRadius() {
        let targetR = baseRadius * targetScale
        currentRadius = currentRadius + (targetR - currentRadius) * 0.18
    }
}

private extension CueBouncingBlobsView {
    func spawn(in size: CGSize) {
        var rng = CueRandomNumberGenerator(0xA11CE5)
        var arr: [CueBlob] = []
        let palette: [Color] = [.purple, .pink, .red, .orange, .yellow, .mint, .blue, .indigo]

        for i in 0..<blobCount {
            let r = CGFloat.random(in: minRadius...maxRadius, using: &rng)
            let px = CGFloat.random(in: r...(size.width - r), using: &rng)
            let py = CGFloat.random(in: r...(size.height - r), using: &rng)
            let speed: CGFloat = CGFloat.random(in: 40...120, using: &rng)
            let ang = CGFloat.random(in: 0...(2 * .pi), using: &rng)
            let v = CGVector(dx: cos(ang) * speed, dy: sin(ang) * speed)
            let color = palette[i % palette.count]

            arr.append(CueBlob(position: CGPoint(x: px, y: py),
                            velocity: v,
                            baseRadius: r,
                            currentRadius: r,
                            color: color))
        }
        blobs = arr
        resolveOverlaps(iterations: 10, in: size)
    }

    func step(in size: CGSize, now: TimeInterval) {
        let t = CACurrentMediaTime()
        var dt = CGFloat(t - lastStepTime)
        
        if dt.isNaN || dt.isInfinite || dt > 0.05 {
            dt = 0.016
        }
        
        lastStepTime = t

        if reduceMotion {
            for i in blobs.indices {
                blobs[i].updateAnimatedRadius()
            }
            return
        }

        for i in blobs.indices {
            blobs[i].integrate(dt: dt)
        }
        for i in blobs.indices {
            collideWithWalls(&blobs[i], bounds: size, bounciness: wallBounciness)
            blobs[i].velocity.dx *= friction
            blobs[i].velocity.dy *= friction
            blobs[i].clampSpeed(to: maxSpeed)
        }

        resolvePairwiseRepulsion(strength: repulsionStrength, dt: dt)

        for i in blobs.indices {
            blobs[i].updateAnimatedRadius()
        }
    }

    func collideWithWalls(_ blob: inout CueBlob, bounds: CGSize, bounciness: CGFloat) {
        let r = blob.currentRadius
        if blob.position.x - r < 0 {
            blob.position.x = r
            blob.velocity.dx = abs(blob.velocity.dx) * bounciness
        } else if blob.position.x + r > bounds.width {
            blob.position.x = bounds.width - r
            blob.velocity.dx = -abs(blob.velocity.dx) * bounciness
        }
        if blob.position.y - r < 0 {
            blob.position.y = r
            blob.velocity.dy = abs(blob.velocity.dy) * bounciness
        } else if blob.position.y + r > bounds.height {
            blob.position.y = bounds.height - r
            blob.velocity.dy = -abs(blob.velocity.dy) * bounciness
        }
    }

    func resolvePairwiseRepulsion(strength: CGFloat, dt: CGFloat) {
        guard blobs.count > 1 else { return }
        for i in 0..<blobs.count {
            for j in (i+1)..<blobs.count {
                var a = blobs[i]
                var b = blobs[j]
                let dx = b.position.x - a.position.x
                let dy = b.position.y - a.position.y
                let dist = max(0.001, hypot(dx, dy))
                let minDist = a.currentRadius + b.currentRadius

                if dist < minDist {
                    let overlap = (minDist - dist)
                    let nx = dx / dist, ny = dy / dist
                    let push = overlap * 0.5 * strength
                    a.position.x -= nx * push
                    a.position.y -= ny * push
                    b.position.x += nx * push
                    b.position.y += ny * push

                    let relVx = b.velocity.dx - a.velocity.dx
                    let relVy = b.velocity.dy - a.velocity.dy
                    let impact = (relVx * nx + relVy * ny)
                    if impact < 0 {
                        let impulse = -impact * 0.7 // 탄성 계수
                        a.velocity.dx -= nx * impulse
                        a.velocity.dy -= ny * impulse
                        b.velocity.dx += nx * impulse
                        b.velocity.dy += ny * impulse
                    }
                    blobs[i] = a; blobs[j] = b
                }
            }
        }
    }

    func resolveOverlaps(iterations: Int, in size: CGSize) {
        for _ in 0..<iterations {
            resolvePairwiseRepulsion(strength: 1.0, dt: 0.016)
            for i in blobs.indices {
                collideWithWalls(&blobs[i], bounds: size, bounciness: 1.0)
            }
        }
    }

    func select(_ id: UUID) {
        for i in blobs.indices {
            blobs[i].targetScale = (blobs[i].id == id) ? selectedScale : 1.0
        }
    }

    func nudgeIntoBounds(in size: CGSize) {
        for i in blobs.indices {
            let r = blobs[i].currentRadius
            blobs[i].position.x = blobs[i].position.x.clamped(r...(size.width - r))
            blobs[i].position.y = blobs[i].position.y.clamped(r...(size.height - r))
        }
        resolveOverlaps(iterations: 6, in: size)
    }
}


private struct CueRandomNumberGenerator: RandomNumberGenerator {
    private var state: UInt64
    init(_ seed: UInt64) { self.state = seed }
    mutating func next() -> UInt64 {
        // xorshift64*
        var x = state
        x ^= x >> 12; x ^= x << 25; x ^= x >> 27
        state = x
        return x &* 2685821657736338717
    }
}

private extension Comparable {
    func clamped(_ range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}


#Preview {
    CueBouncingBlobsView()
        .frame(height: 360)
        .background(.white)
}
