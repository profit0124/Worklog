//
//  WidgetTheme.swift
//  MyWorkLogWidget
//
//  위젯 전용 디자인 토큰/포맷. 앱의 DesignSystem(AppColor/TimeFormat)과 동일한 값을
//  복제한다 — 파일시스템 동기화 그룹 구조상 앱 타깃 파일을 위젯이 공유할 수 없고,
//  DesignSystem을 Data 프레임워크(WorkLogKit)에 두는 것은 계층 경계 위반이므로
//  소규모 토큰만 의도적으로 중복한다.
//

import SwiftUI
import WorkLogKit

enum WidgetColor {
    static let background = Color(hex: 0x0A0A0A)
    static let primary = Color(hex: 0x00D9FF)   // Neon Blue
    static let active = Color(hex: 0x00FF88)    // Neon Green
    static let pause = Color(hex: 0xFFB800)     // Neon Orange
    static let danger = Color(hex: 0xFF2D75)    // Neon Pink
    static let textPrimary = Color.white
    static let textSecondary = Color(hex: 0x8A8F98)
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

enum WidgetFormat {
    /// 기간을 HH:mm:ss 로 (예: 04:12:18).
    static func durationHMS(_ interval: TimeInterval) -> String {
        let total = max(0, Int(interval))
        return String(format: "%02d:%02d:%02d", total / 3600, (total % 3600) / 60, total % 60)
    }
}

extension WorkSessionStatus {
    /// 앱의 `WorkSessionStatus.accentColor`와 동일한 매핑을 유지한다
    /// (ready=primary 강조, completed=textSecondary 차분).
    var widgetAccent: Color {
        switch self {
        case .ready: return WidgetColor.primary
        case .active: return WidgetColor.active
        case .paused: return WidgetColor.pause
        case .completed: return WidgetColor.textSecondary
        }
    }

    var widgetLabel: String {
        switch self {
        case .ready: return "READY"
        case .active: return "ACTIVE"
        case .paused: return "PAUSED"
        case .completed: return "COMPLETED"
        }
    }
}
