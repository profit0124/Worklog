//
//  WorkSessionRepository.swift
//  MyWorkLog
//
//  근무 세션 애그리거트의 영속화 추상화 (Domain).
//

import Foundation

/// 근무 세션(및 그 휴게 구간)의 CRUD/조회 추상화.
///
/// 영속화 백엔드에 독립적이며, 구현체(SwiftData/외부 DB)는 Data 계층에 둔다.
/// 다른 Repository에 의존하지 않는다 — 근무지 연결 등 교차 관심사는 Domain(UseCase)에서 조율한다.
nonisolated public protocol WorkSessionRepository: Sendable {
    /// 새 세션을 생성한다. 포함된 휴게 구간도 함께 저장된다.
    func create(_ session: WorkSession) async throws

    /// 식별자로 단일 세션을 조회한다. 없으면 nil.
    func fetch(id: UUID) async throws -> WorkSession?

    /// 모든 세션을 출근 시각 내림차순으로 조회한다.
    func fetchAll() async throws -> [WorkSession]

    /// 특정 근무지의 진행 중(퇴근 전) 세션을 조회한다. 없으면 nil.
    func fetchActiveSession(workplaceId: UUID) async throws -> WorkSession?

    /// 진행 중(퇴근 전, `clockOutAt == nil`)인 모든 세션을 출근 시각 내림차순으로 조회한다.
    func fetchActiveSessions() async throws -> [WorkSession]

    /// 출근 시각이 `[start, end)` 범위에 드는 세션을 내림차순으로 조회한다.
    func fetchSessions(from start: Date, to end: Date) async throws -> [WorkSession]

    /// 기존 세션을 갱신한다. 휴게 구간은 추가/수정/삭제가 반영된다.
    /// - Throws: `RepositoryError.notFound` 대상이 없을 때.
    func update(_ session: WorkSession) async throws

    /// 식별자로 세션을 삭제한다. 휴게 구간도 함께 삭제된다.
    /// - Throws: `RepositoryError.notFound` 대상이 없을 때.
    func delete(id: UUID) async throws
}
