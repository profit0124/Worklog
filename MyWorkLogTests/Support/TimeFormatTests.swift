//
//  TimeFormatTests.swift
//  MyWorkLogTests
//
//  TimeFormat 포맷 헬퍼 검증.
//

import Testing
import Foundation
@testable import MyWorkLog
@testable import WorkLogKit

@Suite("TimeFormat")
struct TimeFormatTests {

    @Test("durationHMS 기본 변환")
    func durationHMS() {
        #expect(TimeFormat.durationHMS(0) == "00:00:00")
        #expect(TimeFormat.durationHMS(1) == "00:00:01")
        #expect(TimeFormat.durationHMS(61) == "00:01:01")
        #expect(TimeFormat.durationHMS(3661) == "01:01:01")
        #expect(TimeFormat.durationHMS(90_061) == "25:01:01") // 24시간 초과도 누적 표기
    }

    @Test("durationHMS 음수는 0으로 클램프")
    func durationHMSNegative() {
        #expect(TimeFormat.durationHMS(-100) == "00:00:00")
    }

    @Test("durationHMS 소수점 초는 내림")
    func durationHMSTruncates() {
        #expect(TimeFormat.durationHMS(59.9) == "00:00:59")
    }

    @Test("durationHM 분 단위 변환")
    func durationHM() {
        #expect(TimeFormat.durationHM(0) == "00:00")
        #expect(TimeFormat.durationHM(1800) == "00:30")
        #expect(TimeFormat.durationHM(5400) == "01:30")
        #expect(TimeFormat.durationHM(-1) == "00:00")
    }

    @Test("yearMonth 0패딩")
    func yearMonth() {
        #expect(TimeFormat.yearMonth(year: 2026, month: 6) == "2026.06")
        #expect(TimeFormat.yearMonth(year: 2026, month: 12) == "2026.12")
    }

    @Test("dayOfMonth 2자리")
    func dayOfMonth() throws {
        var components = DateComponents()
        components.year = 2026
        components.month = 6
        components.day = 5
        let date = try #require(Calendar.current.date(from: components))
        #expect(TimeFormat.dayOfMonth(date) == "05")
    }

    @Test("clock 시:분")
    func clock() throws {
        var components = DateComponents()
        components.year = 2026
        components.month = 6
        components.day = 5
        components.hour = 9
        components.minute = 3
        let date = try #require(Calendar.current.date(from: components))
        #expect(TimeFormat.clock(date) == "09:03")
    }
}
