//
//  WorkSessionEntityTests.swift
//  MyWorkLogTests
//
//  WorkSession / BreakInterval Domain 엔티티 검증.
//

import Testing
import Foundation
@testable import MyWorkLog

@Suite("WorkSession Entity")
struct WorkSessionEntityTests {

    private let t0 = Date(timeIntervalSince1970: 1_700_000_000)
    private func t(_ hours: Double) -> Date { t0.addingTimeInterval(hours * 3600) }
    private let workplaceId = UUID()

    private func makeSession() -> WorkSession {
        WorkSession(workplaceId: workplaceId, clockInAt: t0) // active (clockOutAt nil, 휴게 없음)
    }

    // MARK: 기본

    @Test("기본 생성은 active, 진행 중")
    func defaultIsActive() {
        let session = makeSession()
        #expect(session.status == .active)
        #expect(session.clockOutAt == nil)
        #expect(session.breaks.isEmpty)
        #expect(session.isInProgress)
        #expect(session.ongoingBreak == nil)
    }

    // MARK: pause / resume

    @Test("pause: active → paused, 진행 중 휴게 생성")
    func pause() {
        var session = makeSession()
        session.pause(at: t(1))
        #expect(session.status == .paused)
        #expect(session.breaks.count == 1)
        #expect(session.ongoingBreak?.startedAt == t(1))
        #expect(session.ongoingBreak?.isOngoing == true)
        #expect(session.updatedAt == t(1))
    }

    @Test("pause: active가 아니면 무시")
    func pauseNoopWhenNotActive() {
        var session = makeSession()
        session.pause(at: t(1))
        session.pause(at: t(2)) // 이미 paused
        #expect(session.breaks.count == 1)
        #expect(session.status == .paused)
    }

    @Test("resume: paused → active, 진행 중 휴게 종료")
    func resume() {
        var session = makeSession()
        session.pause(at: t(1))
        session.resume(at: t(2))
        #expect(session.status == .active)
        #expect(session.ongoingBreak == nil)
        #expect(session.breaks.count == 1)
        #expect(session.breaks[0].endedAt == t(2))
    }

    @Test("resume: paused가 아니면 무시")
    func resumeNoopWhenActive() {
        var session = makeSession()
        session.resume(at: t(1))
        #expect(session.status == .active)
        #expect(session.breaks.isEmpty)
    }

    // MARK: clockOut

    @Test("clockOut: 완료 상태/시각 설정")
    func clockOut() {
        var session = makeSession()
        session.clockOut(at: t(8))
        #expect(session.status == .completed)
        #expect(session.clockOutAt == t(8))
        #expect(!session.isInProgress)
    }

    @Test("clockOut: 진행 중 휴게도 함께 종료")
    func clockOutClosesOngoingBreak() {
        var session = makeSession()
        session.pause(at: t(4))
        session.clockOut(at: t(8))
        #expect(session.status == .completed)
        #expect(session.ongoingBreak == nil)
        #expect(session.breaks[0].endedAt == t(8))
    }

    @Test("clockOut: 이미 완료면 무시")
    func clockOutNoopWhenCompleted() {
        var session = makeSession()
        session.clockOut(at: t(8))
        session.clockOut(at: t(9))
        #expect(session.clockOutAt == t(8))
    }

    // MARK: 계산 프로퍼티

    @Test("durations: 총 8h, 휴게 1h, 실근무 7h")
    func durations() {
        var session = makeSession()
        session.pause(at: t(2))
        session.resume(at: t(3))   // 1시간 휴게
        session.clockOut(at: t(8)) // 총 8시간
        #expect(session.totalDuration == 8 * 3600)
        #expect(session.breakDuration == 1 * 3600)
        #expect(session.workedDuration == 7 * 3600)
    }

    @Test("workedDuration: 휴게가 총시간 초과해도 음수 방지")
    func workedDurationNonNegative() {
        var session = makeSession()
        // 총 1시간인데 휴게 2시간(인위적)
        session.breaks = [BreakInterval(startedAt: t(0), endedAt: t(2))]
        session.clockOut(at: t(1))
        #expect(session.workedDuration == 0)
    }
}

@Suite("BreakInterval Entity")
struct BreakIntervalEntityTests {

    private let t0 = Date(timeIntervalSince1970: 1_700_000_000)

    @Test("종료된 휴게: duration 계산, 진행 중 아님")
    func closedBreak() {
        let interval = BreakInterval(startedAt: t0, endedAt: t0.addingTimeInterval(1800))
        #expect(interval.isOngoing == false)
        #expect(interval.duration == 1800)
    }

    @Test("미종료 휴게: 진행 중")
    func ongoingBreak() {
        let interval = BreakInterval(startedAt: t0, endedAt: nil)
        #expect(interval.isOngoing == true)
    }
}
