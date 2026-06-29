//
//  AppColor.swift
//  MyWorkLog
//
//  다크 테마 네온 팔레트 (CLAUDE.md 디자인 시스템).
//

import SwiftUI
import WorkLogKit

enum AppColor {
    // 배경
    static let background = Color(hex: 0x0A0A0A)
    static let surface = Color(hex: 0x101114)
    static let surfaceElevated = Color(hex: 0x16181D)

    // 네온 액센트
    static let primary = Color(hex: 0x00D9FF)   // Neon Blue
    static let active = Color(hex: 0x00FF88)    // Neon Green
    static let pause = Color(hex: 0xFFB800)     // Neon Orange
    static let danger = Color(hex: 0xFF2D75)    // Neon Pink

    // 텍스트
    static let textPrimary = Color.white
    static let textSecondary = Color(hex: 0x8A8F98)
    static let hairline = Color(hex: 0x2A2D34)
}

extension Color {
    /// 0xRRGGBB 정수 리터럴로 색 생성.
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}
