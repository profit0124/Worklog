//
//  WorkplaceUseCase.swift
//  MyWorkLog
//
//  근무지 관리 비즈니스 로직.
//

import Foundation

/// 근무지 생성/조회/삭제를 조율하는 UseCase.
nonisolated public protocol WorkplaceUseCase: Sendable {
    /// 등록된 근무지가 하나라도 있는지 (최초 실행 판단).
    func hasAnyWorkplace() async throws -> Bool
    /// 근무지 목록(생성순).
    func fetchWorkplaces() async throws -> [Workplace]
    /// 근무지 생성.
    func createWorkplace(
        name: String,
        address: String?,
        latitude: Double?,
        longitude: Double?
    ) async throws -> Workplace
    /// 근무지 수정(이름/주소/휴게 프리셋 등).
    func updateWorkplace(_ workplace: Workplace) async throws
    /// 근무지 삭제.
    func deleteWorkplace(id: UUID) async throws
}

nonisolated public final class WorkplaceUseCaseImpl: WorkplaceUseCase {
    private let repository: WorkplaceRepository

    public init(repository: WorkplaceRepository) {
        self.repository = repository
    }

    public func hasAnyWorkplace() async throws -> Bool {
        try await repository.count() > 0
    }

    public func fetchWorkplaces() async throws -> [Workplace] {
        try await repository.fetchAll()
    }

    public func createWorkplace(
        name: String,
        address: String?,
        latitude: Double?,
        longitude: Double?
    ) async throws -> Workplace {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let workplace = Workplace(
            name: trimmed,
            latitude: latitude,
            longitude: longitude,
            address: address?.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        try await repository.create(workplace)
        return workplace
    }

    public func updateWorkplace(_ workplace: Workplace) async throws {
        var updated = workplace
        updated.name = workplace.name.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.address = workplace.address?.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.updatedAt = .now
        try await repository.update(updated)
    }

    public func deleteWorkplace(id: UUID) async throws {
        try await repository.delete(id: id)
    }
}
