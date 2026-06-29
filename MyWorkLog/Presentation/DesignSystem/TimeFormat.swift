//
//  TimeFormat.swift
//  MyWorkLog
//
//  시간/기간 포맷 헬퍼. 모든 시간 표기는 monospaced digit 사용.
//

import Foundation
import WorkLogKit

nonisolated enum TimeFormat {
    /// 시:분 (예: 09:03).
    static func clock(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f.string(from: date)
    }

    /// 기간을 HH:mm:ss 로 (예: 04:12:18).
    static func durationHMS(_ interval: TimeInterval) -> String {
        let total = max(0, Int(interval))
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        return String(format: "%02d:%02d:%02d", h, m, s)
    }

    /// 기간을 HH:mm 로 (예: 00:30).
    static func durationHM(_ interval: TimeInterval) -> String {
        let total = max(0, Int(interval))
        let h = total / 3600
        let m = (total % 3600) / 60
        return String(format: "%02d:%02d", h, m)
    }

    /// 연.월 (예: 2026.06).
    static func yearMonth(year: Int, month: Int) -> String {
        String(format: "%04d.%02d", year, month)
    }

    /// 일자 2자리 (예: 22).
    static func dayOfMonth(_ date: Date) -> String {
        let day = Calendar.current.component(.day, from: date)
        return String(format: "%02d", day)
    }
}
