//
//  EditRecordViewModelTests.swift
//  MyWorkLogTests
//
//  근무기록 편집 — 휴게 구간 유효성 검증.
//

import Testing
import Foundation
@testable import MyWorkLog

@MainActor
@Suite("EditRecordViewModel 휴게 검증")
struct EditRecordViewModelTests {

    private let t0 = Date(timeIntervalSince1970: 1_700_000_000)
    private func t(_ hours: Double) -> Date { t0.addingTimeInterval(hours * 3600) }

    /// 인메모리 DB로 편집 모드 ViewModel을 구성한다.
    private func makeModel(_ session: WorkSession) throws -> EditRecordViewModel {
        let db = try Database(isStoredInMemoryOnly: true)
        return EditRecordViewModel(
            mode: .edit(session),
            workplaceUseCase: WorkplaceUseCaseImpl(repository: WorkplaceRepositoryImpl(database: db)),
            sessionUseCase: WorkSessionUseCaseImpl(repository: WorkSessionRepositoryImpl(database: db))
        )
    }

    /// 세션을 미리 영속화한 뒤 편집 모드 ViewModel과 UseCase를 함께 반환한다(save 왕복 검증용).
    private func makeModelPersisted(_ session: WorkSession) async throws -> (EditRecordViewModel, WorkSessionUseCase) {
        let db = try Database(isStoredInMemoryOnly: true)
        let sessionUseCase = WorkSessionUseCaseImpl(repository: WorkSessionRepositoryImpl(database: db))
        try await sessionUseCase.addManualSession(session)
        let model = EditRecordViewModel(
            mode: .edit(session),
            workplaceUseCase: WorkplaceUseCaseImpl(repository: WorkplaceRepositoryImpl(database: db)),
            sessionUseCase: sessionUseCase
        )
        return (model, sessionUseCase)
    }

    private func completedSession(breaks: [BreakInterval] = []) -> WorkSession {
        WorkSession(workplaceId: UUID(), clockInAt: t0, clockOutAt: t(8), breaks: breaks)
    }

    @Test("근무 구간 내부의 단일 휴게는 유효")
    func validBreakWithinWork() throws {
        let model = try makeModel(completedSession(
            breaks: [BreakInterval(startedAt: t(3), endedAt: t(4))]
        ))
        #expect(model.breakValidationError == nil)
    }

    @Test("출근 이전 휴게는 거부")
    func breakBeforeClockIn() throws {
        let model = try makeModel(completedSession())
        model.breaks = [BreakInterval(startedAt: t(-1), endedAt: t(1))]
        #expect(model.breakValidationError != nil)
        #expect(model.canSave == false)
    }

    @Test("퇴근 이후 휴게는 거부")
    func breakAfterClockOut() throws {
        let model = try makeModel(completedSession())
        model.breaks = [BreakInterval(startedAt: t(7), endedAt: t(9))]
        #expect(model.breakValidationError != nil)
    }

    @Test("겹치는 휴게는 거부")
    func overlappingBreaks() throws {
        let model = try makeModel(completedSession())
        model.breaks = [
            BreakInterval(startedAt: t(2), endedAt: t(4)),
            BreakInterval(startedAt: t(3), endedAt: t(5)),
        ]
        #expect(model.breakValidationError != nil)
    }

    @Test("종료가 시작보다 빠르면 거부")
    func endBeforeStart() throws {
        let model = try makeModel(completedSession())
        model.breaks = [BreakInterval(startedAt: t(4), endedAt: t(3))]
        #expect(model.breakValidationError != nil)
    }

    @Test("addBreak 기본값은 근무 구간 안에 들어와 검증 통과")
    func addBreakDefaultsValid() throws {
        let model = try makeModel(completedSession())
        model.addBreak()
        #expect(model.breakValidationError == nil)
        #expect(model.canSave == true)
    }

    @Test("출근==퇴근 신규 기록에서 addBreak는 0길이라 검증 통과")
    func addBreakWhenZeroWindow() throws {
        // 출근/퇴근 동일 시각(신규 기록 직후 상태 모사)
        let model = try makeModel(WorkSession(workplaceId: UUID(), clockInAt: t0, clockOutAt: t0))
        model.addBreak()
        #expect(model.breakValidationError == nil) // start == end, 근무 구간 경계 내
    }

    // MARK: 진행 중 예약 휴게 보존 (리뷰 #1)

    /// 미래 예약 시각을 가진 진행 중 예약 휴게가 든 진행 중 세션.
    private func ongoingScheduledSession() -> (WorkSession, BreakInterval) {
        let scheduled = BreakInterval(
            startedAt: Date.now.addingTimeInterval(-600),     // 10분 전 시작
            endedAt: nil,
            scheduledEnd: Date.now.addingTimeInterval(1800)   // 30분 뒤 자동 재개(미래)
        )
        let session = WorkSession(
            workplaceId: UUID(),
            clockInAt: Date.now.addingTimeInterval(-3600),
            clockOutAt: nil,
            breaks: [scheduled]
        )
        return (session, scheduled)
    }

    @Test("진행 중 예약 휴게는 편집 로드 시 scheduledEnd를 보존한다")
    func ongoingScheduledPreservedOnLoad() throws {
        let (session, scheduled) = ongoingScheduledSession()
        let model = try makeModel(session)
        #expect(model.breaks.count == 1)
        #expect(model.breaks[0].endedAt == nil)
        #expect(model.breaks[0].scheduledEnd == scheduled.scheduledEnd) // 보존됨
        #expect(model.breaks[0].isScheduled)
    }

    @Test("진행 중 예약 휴게를 수정 없이 저장해도 예약(자동 재개)이 유지된다")
    func ongoingScheduledPreservedOnSave() async throws {
        let (session, scheduled) = ongoingScheduledSession()
        let (model, useCase) = try await makeModelPersisted(session)
        #expect(!model.hasClockOut)        // 진행 중(퇴근 없음)
        #expect(model.canSave)
        let ok = await model.save()
        #expect(ok)

        let saved = try #require(try await useCase.session(id: session.id))
        #expect(saved.status == .paused)   // 여전히 예약 진행 중
        #expect(saved.breaks[0].scheduledEnd == scheduled.scheduledEnd)
        #expect(saved.breaks[0].isScheduled)
    }

    // MARK: 완료 저장 시 미종료 휴게 닫기 (리뷰 #2)

    @Test("퇴근 기록을 활성화해 완료 저장하면 미종료 휴게가 퇴근 시각에 닫힌다")
    func completingClosesUnfinishedBreak() async throws {
        // 일시정지(무기한 휴게) 진행 중 세션
        let ongoing = BreakInterval(startedAt: Date.now.addingTimeInterval(-600), endedAt: nil)
        let session = WorkSession(
            workplaceId: UUID(),
            clockInAt: Date.now.addingTimeInterval(-3600),
            clockOutAt: nil,
            breaks: [ongoing]
        )
        let (model, useCase) = try await makeModelPersisted(session)

        // 퇴근 기록 포함으로 전환 후 저장
        model.hasClockOut = true
        model.clockOutAt = Date.now
        #expect(model.canSave)
        let ok = await model.save()
        #expect(ok)

        let saved = try #require(try await useCase.session(id: session.id))
        #expect(saved.status == .completed)
        #expect(saved.ongoingBreak == nil)                 // 진행 중 휴게 없음
        #expect(saved.breaks[0].endedAt == model.clockOutAt) // 퇴근 시각에 닫힘
        // 완료 후 휴게시간이 .now로 증가하지 않고 고정된다.
        let d1 = saved.breakDuration
        #expect(d1 == saved.breaks[0].endedAt!.timeIntervalSince(saved.breaks[0].startedAt))
    }

    @Test("예약 종료 후 완료 저장: 휴게는 scheduledEnd에 닫힌다(퇴근시각 아님)")
    func completingClosesAtScheduledEndWhenEarlier() async throws {
        let clockIn = Date.now.addingTimeInterval(-7200)
        let session = WorkSession(workplaceId: UUID(), clockInAt: clockIn, clockOutAt: nil)
        let (model, useCase) = try await makeModelPersisted(session)

        // 편집 화면이 진행 중 예약 휴게를 들고 있는 상태(예약 종료시각 < 퇴근시각)
        let started = clockIn.addingTimeInterval(600)
        let scheduledEnd = started.addingTimeInterval(3600) // 60분 예약
        model.breaks = [BreakInterval(startedAt: started, endedAt: nil, scheduledEnd: scheduledEnd)]
        model.hasClockOut = true
        model.clockOutAt = scheduledEnd.addingTimeInterval(1800) // 예약 종료 30분 뒤 퇴근

        #expect(model.canSave)
        let ok = await model.save()
        #expect(ok)

        let saved = try #require(try await useCase.session(id: session.id))
        #expect(saved.breaks[0].endedAt == scheduledEnd) // 퇴근시각이 아니라 예약 종료시각
        #expect(saved.breakDuration == 3600)             // 60분(90분 과다계산 아님)
    }

    @Test("예약 종료 전 완료 저장: 휴게는 퇴근 시각에 닫힌다(조기 종료)")
    func completingClosesAtClockOutWhenEarlier() async throws {
        let clockIn = Date.now.addingTimeInterval(-7200)
        let session = WorkSession(workplaceId: UUID(), clockInAt: clockIn, clockOutAt: nil)
        let (model, useCase) = try await makeModelPersisted(session)

        let started = clockIn.addingTimeInterval(600)
        let scheduledEnd = started.addingTimeInterval(3600) // 60분 예약
        model.breaks = [BreakInterval(startedAt: started, endedAt: nil, scheduledEnd: scheduledEnd)]
        model.hasClockOut = true
        model.clockOutAt = started.addingTimeInterval(1800) // 예약 전(30분 만에) 퇴근

        #expect(model.canSave)
        let ok = await model.save()
        #expect(ok)

        let saved = try #require(try await useCase.session(id: session.id))
        #expect(saved.breaks[0].endedAt == model.clockOutAt) // 조기 종료 → 퇴근시각
        #expect(saved.breakDuration == 1800)                 // 30분
    }
}
