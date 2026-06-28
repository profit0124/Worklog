//
//  WorkSessionUseCase.swift
//  MyWorkLog
//
//  근무 세션 흐름(출근/일시정지/재개/퇴근) 및 기록 관리 비즈니스 로직.
//

import Foundation

/// 근무 흐름 관련 도메인 에러.
nonisolated public enum WorkSessionError: Error, Equatable {
    /// 이미 진행 중인 세션이 있어 새 출근을 막음.
    case alreadyClockedIn
    /// 대상 세션을 찾을 수 없음.
    case sessionNotFound
    /// 현재 상태에서 허용되지 않는 전이.
    case invalidTransition
}

/// 근무지별 "오늘" 요약 — Home 카드 구성을 위한 Domain 집계 결과.
///
/// 근무지는 `workplaceId` 로만 키잉되며, 근무지 메타데이터(이름 등)는 호출 측에서 결합한다
/// (WorkSession 애그리거트는 Workplace를 알지 못한다).
nonisolated public struct WorkplaceDailySummary: Sendable {
    /// 진행 중(출근~퇴근 전) 세션. 날짜 무관 — 자정을 넘긴 세션도 포함. 없으면 nil.
    public var activeSession: WorkSession?
    /// 오늘 완료한 세션(출근 시각 내림차순).
    public var completedToday: [WorkSession]

    public init(activeSession: WorkSession? = nil, completedToday: [WorkSession] = []) {
        self.activeSession = activeSession
        self.completedToday = completedToday
    }
}

/// 근무 세션 흐름과 기록 CRUD를 조율하는 UseCase.
///
/// Repository(들)에만 의존하며, 상태 전이는 Domain 엔티티의 메서드를 사용한다.
nonisolated public protocol WorkSessionUseCase: Sendable {
    /// 근무지에 출근한다. 이미 진행 중 세션이 있으면 `alreadyClockedIn`.
    func clockIn(workplaceId: UUID) async throws -> WorkSession
    /// 일시정지.
    func pause(sessionId: UUID) async throws -> WorkSession
    /// 재개.
    func resume(sessionId: UUID) async throws -> WorkSession
    /// 퇴근.
    func clockOut(sessionId: UUID) async throws -> WorkSession
    /// 예약 재개가 걸린 휴게를 지금 시작한다(프리셋 원탭용). active → paused, `minutes` 뒤 자동 재개.
    func startScheduledBreak(sessionId: UUID, minutes: Int, note: String?) async throws -> WorkSession

    /// 식별자로 단일 세션 조회(없으면 nil).
    func session(id: UUID) async throws -> WorkSession?
    /// 근무지의 진행 중 세션(없으면 nil).
    func activeSession(workplaceId: UUID) async throws -> WorkSession?
    /// 근무지별 "오늘" 요약(진행 중 세션 + 오늘 완료 세션)을 한 번에 집계한다.
    /// 데이터가 있는 근무지만 키로 포함된다. `now` 는 "오늘" 경계 계산의 기준 시각.
    func todaySummaries(now: Date) async throws -> [UUID: WorkplaceDailySummary]
    /// 해당 연/월에 출근한 세션 목록(내림차순).
    func monthlySessions(year: Int, month: Int) async throws -> [WorkSession]
    /// 출근 시각이 `[start, end)` 범위인 세션 목록(내림차순).
    func sessions(from start: Date, to end: Date) async throws -> [WorkSession]

    /// 수동 기록 추가.
    func addManualSession(_ session: WorkSession) async throws
    /// 기록 수정.
    func updateSession(_ session: WorkSession) async throws
    /// 기록 삭제.
    func deleteSession(id: UUID) async throws
}

nonisolated public extension WorkSessionUseCase {
    /// 현재 시각 기준 `todaySummaries(now:)` 편의 오버로드.
    func todaySummaries() async throws -> [UUID: WorkplaceDailySummary] {
        try await todaySummaries(now: .now)
    }
}

nonisolated public final class WorkSessionUseCaseImpl: WorkSessionUseCase {
    private let repository: WorkSessionRepository

    public init(repository: WorkSessionRepository) {
        self.repository = repository
    }

    public func clockIn(workplaceId: UUID) async throws -> WorkSession {
        if try await repository.fetchActiveSession(workplaceId: workplaceId) != nil {
            throw WorkSessionError.alreadyClockedIn
        }
        let session = WorkSession(workplaceId: workplaceId)
        try await repository.create(session)
        return session
    }

    public func pause(sessionId: UUID) async throws -> WorkSession {
        try await mutate(sessionId) { $0.pause() }
    }

    public func resume(sessionId: UUID) async throws -> WorkSession {
        try await mutate(sessionId) { $0.resume() }
    }

    public func clockOut(sessionId: UUID) async throws -> WorkSession {
        try await mutate(sessionId) { $0.clockOut() }
    }

    public func startScheduledBreak(sessionId: UUID, minutes: Int, note: String?) async throws -> WorkSession {
        try await mutate(sessionId) { $0.startScheduledBreak(minutes: minutes, note: note) }
    }

    public func session(id: UUID) async throws -> WorkSession? {
        try await repository.fetch(id: id)
    }

    public func activeSession(workplaceId: UUID) async throws -> WorkSession? {
        try await repository.fetchActiveSession(workplaceId: workplaceId)
    }

    public func todaySummaries(now: Date) async throws -> [UUID: WorkplaceDailySummary] {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: now)
        let end = calendar.date(byAdding: .day, value: 1, to: start) ?? start

        // 진행 중 세션은 날짜 무관(자정을 넘긴 세션 포함), 완료 세션은 오늘 범위로 한정.
        let active = try await repository.fetchActiveSessions()
        let completedToday = try await repository.fetchSessions(from: start, to: end)
            .filter { $0.status == .completed }

        var summaries: [UUID: WorkplaceDailySummary] = [:]
        // active/completed 모두 내림차순으로 도착하므로 first가 최신.
        for session in active where summaries[session.workplaceId]?.activeSession == nil {
            summaries[session.workplaceId, default: WorkplaceDailySummary()].activeSession = session
        }
        for session in completedToday {
            summaries[session.workplaceId, default: WorkplaceDailySummary()].completedToday.append(session)
        }
        return summaries
    }

    public func monthlySessions(year: Int, month: Int) async throws -> [WorkSession] {
        let calendar = Calendar.current
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = 1
        guard let start = calendar.date(from: components),
              let end = calendar.date(byAdding: .month, value: 1, to: start) else {
            return []
        }
        return try await repository.fetchSessions(from: start, to: end)
    }

    public func sessions(from start: Date, to end: Date) async throws -> [WorkSession] {
        try await repository.fetchSessions(from: start, to: end)
    }

    public func addManualSession(_ session: WorkSession) async throws {
        try await repository.create(session)
    }

    public func updateSession(_ session: WorkSession) async throws {
        var updated = session
        updated.updatedAt = .now
        try await repository.update(updated)
    }

    public func deleteSession(id: UUID) async throws {
        try await repository.delete(id: id)
    }

    /// 세션을 조회해 상태 전이를 적용하고 저장한 뒤 갱신본을 반환.
    private func mutate(
        _ sessionId: UUID,
        _ transform: (inout WorkSession) -> Void
    ) async throws -> WorkSession {
        guard var session = try await repository.fetch(id: sessionId) else {
            throw WorkSessionError.sessionNotFound
        }
        transform(&session)
        try await repository.update(session)
        return session
    }
}
