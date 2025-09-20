//
//  Shimmer.swift
//  CueSwiftUI
//
//  Created by JK Jeon on 6/20/25.
//

import Foundation

import SwiftUI

public struct CueShimmerModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var isActive: Bool
    var baseColour: Color
    var highlightOpacity: Double
    var angle: Double
    var speed: Double
    var band: CGFloat
    var applyRedaction: Bool

    public func body(content: Content) -> some View {
        guard isActive else { return AnyView(content) }

        return AnyView(
            content
                .if(applyRedaction) { view in
                    view
                        .redacted(reason: .placeholder)
                        .foregroundStyle(baseColour)
                }
                .overlay {
                    if !reduceMotion {
                        CueShimmerBand(
                            angle: angle,
                            speed: speed,
                            band: band,
                            highlightOpacity: highlightOpacity
                        )
                        .mask(content)
                        .allowsHitTesting(false)
                    }
                }
        )
    }
}

fileprivate struct CueShimmerBand: View {
    var angle: Double
    var speed: Double
    var band: CGFloat
    var highlightOpacity: Double

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let longSide = max(w, h)
            let overscan: CGFloat = 2.4
            let rad = angle * .pi / 180
            let travel = hypot(w, h) * 1.8

            TimelineView(.animation) { ctx in
                let t = ctx.date.timeIntervalSinceReferenceDate * max(0.1, speed)
                let phase = CGFloat(t - floor(t)) * 2 - 1
                let offsetX = cos(rad) * phase * travel
                let offsetY = sin(rad) * phase * travel

                let stops: [Gradient.Stop] = [
                    .init(color: .white.opacity(0.0), location: 0.00),
                    .init(color: .white.opacity(0.0), location: 0.35),
                    .init(color: .white.opacity(highlightOpacity), location: 0.50),
                    .init(color: .white.opacity(0.0), location: 0.65),
                    .init(color: .white.opacity(0.0), location: 1.00),
                ]

                LinearGradient(gradient: Gradient(stops: stops), startPoint: .leading, endPoint: .trailing)
                    .frame(
                        width: longSide * max(0.40, band) * overscan * 2,
                        height: longSide * overscan
                    )
                    .rotationEffect(.degrees(angle))
                    .offset(x: offsetX, y: offsetY)
                    .blur(radius: 1.6)
                    .compositingGroup()
                    .blendMode(.plusLighter)
            }
        }
    }
}

public extension View {
    func cueShimmer(
        active: Bool = true,
        base: Color = .gray.opacity(0.25),
        angle: Double = 22,
        speed: Double = 1.2,
        band: CGFloat = 0.38,
        highlight: Double = 0.45,
        redaction: Bool = true
    ) -> some View {
        modifier(
            CueShimmerModifier(
                isActive: active,
                baseColour: base,
                highlightOpacity: highlight,
                angle: angle,
                speed: speed,
                band: band,
                applyRedaction: redaction
            )
        )
    }
}

fileprivate extension View {
    @ViewBuilder
    func `if`<V: View>(_ condition: Bool, transform: (Self) -> V) -> some View {
        if condition { transform(self) } else { self }
    }
}

#Preview() {
    VStack(alignment: .leading, spacing: 16) {
        Group {
            RoundedRectangle(cornerRadius: 8).frame(height: 16)
            RoundedRectangle(cornerRadius: 8).frame(height: 16)
            RoundedRectangle(cornerRadius: 8).frame(width: 180, height: 16)
        }
        .cueShimmer(active: true)

        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 12).frame(width: 56, height: 56)
            VStack(alignment: .leading, spacing: 8) {
                RoundedRectangle(cornerRadius: 8).frame(height: 16)
                RoundedRectangle(cornerRadius: 8).frame(height: 12)
                RoundedRectangle(cornerRadius: 8).frame(width: 120, height: 12)
            }
            Spacer()
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 16).fill(.gray.opacity(0.12)))
        .cueShimmer(active: true, angle: 20, speed: 1.1, band: 0.34)
    }
    .padding()
    .background(Color(uiColor: .systemBackground).ignoresSafeArea())
}
