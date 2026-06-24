//
//  WorkplaceRepository.swift
//  MyWorkLog
//
//  근무지 애그리거트의 영속화 추상화 (Domain).
//

import Foundation

/// 근무지의 CRUD/조회 추상화.
///
/// 세션 Repository와 독립적이다 — 세션-근무지 연결은 Domain(UseCase) 계층에서 조율한다.
nonisolated public protocol WorkplaceRepository: Sendable {
    /// 새 근무지를 생성한다.
    func create(_ workplace: Workplace) async throws

    /// 식별자로 단일 근무지를 조회한다. 없으면 nil.
    func fetch(id: UUID) async throws -> Workplace?

    /// 모든 근무지를 생성 시각 오름차순으로 조회한다.
    func fetchAll() async throws -> [Workplace]

    /// 등록된 근무지 수. 최초 실행 판단에 사용.
    func count() async throws -> Int

    /// 기존 근무지를 갱신한다.
    /// - Throws: `RepositoryError.notFound` 대상이 없을 때.
    func update(_ workplace: Workplace) async throws

    /// 식별자로 근무지를 삭제한다.
    /// - Throws: `RepositoryError.notFound` 대상이 없을 때.
    func delete(id: UUID) async throws
}
