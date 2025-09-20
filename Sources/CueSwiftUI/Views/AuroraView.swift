//
//  AuroraView.swift
//  CueSwiftUI
//
//  Created by Junkyu Jeon on 6/24/25.
//

import Foundation

import SwiftUI

public struct CueAuroraView: View {
    public var colors: [Color] = [.purple, .pink, .orange, .yellow, .blue]
    public var blobCount: Int = 5
    public var speed: Double = 0.25
    public var blurRadius: CGFloat = 120
    public var opacity: Double = 0.85
    public var seed: Int = 42

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        colors: [Color] = [.purple, .pink, .orange, .yellow, .blue],
        blobCount: Int = 5,
        speed: Double = 0.25,
        blurRadius: CGFloat = 120,
        opacity: Double = 0.85,
        seed: Int = 42
    ) {
        self.colors = colors
        self.blobCount = max(1, blobCount)
        self.speed = speed
        self.blurRadius = blurRadius
        self.opacity = opacity
        self.seed = seed
    }

    public var body: some View {
        GeometryReader { geo in
            let size = geo.size

            TimelineView(.animation) { timeline in
                let t = timeline.date.timeIntervalSinceReferenceDate

                ZStack {
                    ForEach(0..<blobCount, id: \.self) { i in
                        let p = blobParams(index: i, t: t, size: size)
                        Circle()
                            .fill(colors[i % colors.count])
                            .frame(width: p.radius * 2, height: p.radius * 2)
                            .position(p.position)
                            .blur(radius: blurRadius)
                            .opacity(opacity)
                            .blendMode(.plusLighter)
                    }
                }
                .compositingGroup()
                .ignoresSafeArea()
                .animation(reduceMotion ? nil : .linear(duration: 1/60), value: t)
            }
        }
        .allowsHitTesting(false)
    }

    private func blobParams(index: Int, t: TimeInterval, size: CGSize) -> (position: CGPoint, radius: CGFloat) {
        func rnd(_ a: Double, _ b: Double, salt: Int) -> Double {
            var x = UInt64(seed ^ (index &* 0x9E3779B1) ^ salt)
            x ^= x >> 33; x &*= 0xff51afd7ed558ccd
            x ^= x >> 33; x &*= 0xc4ceb9fe1a85ec53
            x ^= x >> 33
            let u = Double(x % UInt64.max) / Double(UInt64.max)
            return a + (b - a) * u
        }

        let w = Double(size.width), h = Double(size.height)
        let cx = w * 0.5, cy = h * 0.5

        let baseR   = rnd(min(w,h)*0.18, min(w,h)*0.32, salt: 11)
        let orbitX  = rnd(w*0.18, w*0.42, salt: 21)
        let orbitY  = rnd(h*0.18, h*0.42, salt: 31)
        let phase   = rnd(0, .pi*2, salt: 41)
        let omega   = rnd(0.4, 1.2, salt: 51) * speed
        let wobble  = rnd(0.85, 1.15, salt: 61)

        if UIAccessibility.isReduceMotionEnabled {
            let px = cx + cos(phase) * orbitX
            let py = cy + sin(phase) * orbitY
            return (CGPoint(x: px, y: py), baseR)
        }

        let angle = phase + omega * t
        let px = cx + cos(angle) * orbitX
        let py = cy + sin(angle) * orbitY
        let r  = baseR * (0.95 + 0.1 * sin(angle * wobble))

        return (CGPoint(x: px, y: py), r)
    }
}

#Preview {
    ZStack {
        CueAuroraView(
            colors: [.purple, .pink, .orange, .yellow, .blue, .green, .red],
            blobCount: 8,
            speed: 0.7,
            blurRadius: 140,
            opacity: 0.9
        )
        VStack(spacing: 12) {
            Text("Welcome")
                .font(.system(size: 42, weight: .bold))
            Text("Make beautiful things!")
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 40)
        .frame(maxWidth: .infinity)
        .background {
            Color.white
        }
    }
    .frame(height: 320)
}
