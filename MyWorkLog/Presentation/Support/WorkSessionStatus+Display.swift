//
//  WorkSessionStatus+Display.swift
//  MyWorkLog
//
//  상태의 UI 표기/색상 매핑 (Presentation 전용).
//

import SwiftUI
import WorkLogKit

extension WorkSessionStatus {
    /// 카드에 표시되는 라벨 (READY/ACTIVE/PAUSED/COMPLETED).
    var displayLabel: String {
        switch self {
        case .ready: "READY"
        case .active: "ACTIVE"
        case .paused: "PAUSED"
        case .completed: "COMPLETED"
        }
    }

    /// 상태별 네온 색상.
    var accentColor: Color {
        switch self {
        case .ready: AppColor.primary
        case .active: AppColor.active
        case .paused: AppColor.pause
        case .completed: AppColor.textSecondary
        }
    }
}
