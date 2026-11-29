//
//  LiquidGlassStyles.swift
//  isowebapps
//
//  Created on 23/08/2026.
//
//  Description:
//  Provides customizable "Liquid Glass" visual styling modifiers for SwiftUI views.
//  Combines ultra-thin materials, specular highlight gradient borders, and multi-layer
//  drop shadows for a modern translucent aesthetic across iOS and macOS.
//

import SwiftUI

/// Liquid Glass visual card modifier for tiles, panels, and containers
struct LiquidGlassCardModifier: ViewModifier {
    @Environment(\.colorScheme) var colorScheme
    var cornerRadius: CGFloat = 20
    
    func body(content: Content) -> some View {
        let isDark = colorScheme == .dark
        let cardShape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let fillColor: Color = isDark ? Color(white: 0.18).opacity(0.88) : Color.white.opacity(0.88)
        let strokeGradient = LinearGradient(
            colors: [
                Color.white.opacity(isDark ? 0.35 : 0.8),
                Color.white.opacity(isDark ? 0.05 : 0.2)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        let shadowColor = Color.black.opacity(isDark ? 0.2 : 0.04)

        return content
            .background(
                cardShape
                    .fill(fillColor)
                    .overlay(
                        cardShape
                            .stroke(strokeGradient, lineWidth: 1)
                    )
                    .shadow(
                        color: shadowColor,
                        radius: 4,
                        x: 0,
                        y: 2
                    )
            )
    }
}

/// Liquid Glass button modifier for floating navigation and toolbar buttons
struct LiquidGlassButtonModifier: ViewModifier {
    @Environment(\.colorScheme) var colorScheme
    var cornerRadius: CGFloat = 14
    
    func body(content: Content) -> some View {
        let isDark = colorScheme == .dark
        let buttonShape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let fillColor: Color = isDark ? Color(white: 0.28).opacity(0.85) : Color.white.opacity(0.95)
        let strokeGradient = LinearGradient(
            colors: [
                Color.white.opacity(isDark ? 0.45 : 1.0),
                Color.white.opacity(isDark ? 0.1 : 0.4)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        let shadowColor = Color.black.opacity(isDark ? 0.35 : 0.1)

        return content
            .background(
                buttonShape
                    .fill(fillColor)
                    .overlay(
                        buttonShape
                            .stroke(strokeGradient, lineWidth: 1)
                    )
                    .shadow(
                        color: shadowColor,
                        radius: 5,
                        x: 0,
                        y: 2.5
                    )
            )
            .contentShape(buttonShape)
    }
}

extension View {
    /// Applies the Liquid Glass translucent card style
    func liquidGlassCard(cornerRadius: CGFloat = 20) -> some View {
        modifier(LiquidGlassCardModifier(cornerRadius: cornerRadius))
    }
    
    /// Applies the Liquid Glass button style with interactive shape bounds
    func liquidGlassButton(cornerRadius: CGFloat = 14) -> some View {
        modifier(LiquidGlassButtonModifier(cornerRadius: cornerRadius))
    }
}
