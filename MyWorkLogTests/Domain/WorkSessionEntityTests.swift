//
//  WorkSessionEntityTests.swift
//  MyWorkLogTests
//
//  WorkSession / BreakInterval Domain 엔티티 검증.
//

import Testing
import Foundation
@testable import MyWorkLog
@testable import WorkLogKit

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

    // MARK: startScheduledBreak (프리셋 예약 휴게)

    @Test("startScheduledBreak: 즉시 PAUSED + 예약 종료시각 설정")
    func startScheduledBreak() {
        // scheduledEnd는 실제 Date.now와 비교되므로 미래 시각(now 기준)으로 시작한다.
        var session = makeSession()
        let now = Date.now
        session.startScheduledBreak(minutes: 60, note: "점심", at: now)
        #expect(session.status == .paused)          // 예약 시각(now+60분) 전이라 진행 중
        #expect(session.breaks.count == 1)
        #expect(session.breaks[0].startedAt == now)
        #expect(session.breaks[0].endedAt == nil)
        #expect(session.breaks[0].scheduledEnd == now.addingTimeInterval(60 * 60))
        #expect(session.breaks[0].note == "점심")
        #expect(session.breaks[0].isScheduled)
        #expect(session.updatedAt == now)
    }

    @Test("startScheduledBreak: 예약 시각이 지나면 자동 재개(ACTIVE), 휴게=minutes")
    func scheduledBreakAutoResumes() {
        var session = WorkSession(workplaceId: workplaceId, clockInAt: Date.now.addingTimeInterval(-3 * 3600))
        // 2시간 전 시작, 1시간 전 예약 종료 → 이미 자동 재개됨
        session.breaks = [BreakInterval(
            startedAt: Date.now.addingTimeInterval(-2 * 3600),
            endedAt: nil,
            scheduledEnd: Date.now.addingTimeInterval(-1 * 3600)
        )]
        #expect(session.status == .active)          // 예약 시각 지남 → 자동 재개
        #expect(session.ongoingBreak == nil)
        #expect(abs(session.breakDuration - 3600) < 1) // scheduledEnd - startedAt = 1시간
    }

    @Test("startScheduledBreak: 예약 전이면 진행 중(PAUSED)으로 카운트")
    func scheduledBreakOngoingBeforeEnd() {
        var session = makeSession()
        session.breaks = [BreakInterval(
            startedAt: Date.now.addingTimeInterval(-600), // 10분 전 시작
            endedAt: nil,
            scheduledEnd: Date.now.addingTimeInterval(3000) // 50분 뒤 예약
        )]
        #expect(session.status == .paused)
        #expect(session.ongoingBreak != nil)
    }

    @Test("startScheduledBreak: 재개로 예약보다 일찍 종료 가능")
    func scheduledBreakEarlyResume() {
        var session = makeSession()
        let now = Date.now
        session.startScheduledBreak(minutes: 60, at: now)   // 예약 now+60분(미래) → paused
        #expect(session.status == .paused)
        let resumeAt = now.addingTimeInterval(30 * 60)
        session.resume(at: resumeAt)                         // 30분 만에 조기 재개
        #expect(session.status == .active)
        #expect(session.breaks[0].endedAt == resumeAt)       // 명시 종료가 우선
        #expect(session.breaks[0].duration == 30 * 60)
    }

    @Test("startScheduledBreak: active 아님/0분 이하면 무시")
    func startScheduledBreakIgnored() {
        var session = makeSession()
        session.startScheduledBreak(minutes: 0, at: t(3))
        #expect(session.breaks.isEmpty)
        session.pause(at: t(1)) // 이미 paused
        session.startScheduledBreak(minutes: 60, at: t(2))
        #expect(session.breaks.count == 1) // pause로 만든 1개뿐, 예약 추가 안 됨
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
