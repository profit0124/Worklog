//
//  WorkplaceRepositoryTests.swift
//  MyWorkLogTests
//
//  WorkplaceRepositoryImpl CRUD 검증 (인메모리 Database).
//

import Testing
import Foundation
@testable import MyWorkLog

@Suite("WorkplaceRepository")
struct WorkplaceRepositoryTests {

    private func makeRepository() throws -> WorkplaceRepositoryImpl {
        let database = try Database(isStoredInMemoryOnly: true)
        return WorkplaceRepositoryImpl(database: database)
    }

    @Test("create 후 fetch")
    func createAndFetch() async throws {
        let repo = try makeRepository()
        let workplace = Workplace(name: "강남 오피스", address: "테헤란로")
        try await repo.create(workplace)

        let fetched = try #require(try await repo.fetch(id: workplace.id))
        #expect(fetched.id == workplace.id)
        #expect(fetched.name == "강남 오피스")
        #expect(fetched.address == "테헤란로")
    }

    @Test("count / fetchAll 생성순")
    func countAndOrder() async throws {
        let repo = try makeRepository()
        let first = Workplace(name: "A", createdAt: Date(timeIntervalSince1970: 1000))
        let second = Workplace(name: "B", createdAt: Date(timeIntervalSince1970: 2000))
        try await repo.create(second)
        try await repo.create(first)

        #expect(try await repo.count() == 2)
        let all = try await repo.fetchAll()
        #expect(all.map(\.name) == ["A", "B"]) // createdAt 오름차순
    }

    @Test("update 반영")
    func update() async throws {
        let repo = try makeRepository()
        var workplace = Workplace(name: "old")
        try await repo.create(workplace)
        workplace.name = "new"
        workplace.address = "주소"
        try await repo.update(workplace)

        let fetched = try #require(try await repo.fetch(id: workplace.id))
        #expect(fetched.name == "new")
        #expect(fetched.address == "주소")
    }

    @Test("update: 없는 대상은 notFound")
    func updateNotFound() async throws {
        let repo = try makeRepository()
        await #expect(throws: RepositoryError.notFound) {
            try await repo.update(Workplace(name: "ghost"))
        }
    }

    @Test("delete 후 조회 nil")
    func delete() async throws {
        let repo = try makeRepository()
        let workplace = Workplace(name: "to delete")
        try await repo.create(workplace)
        try await repo.delete(id: workplace.id)

        #expect(try await repo.fetch(id: workplace.id) == nil)
        #expect(try await repo.count() == 0)
    }

    @Test("delete: 없는 대상은 notFound")
    func deleteNotFound() async throws {
        let repo = try makeRepository()
        await #expect(throws: RepositoryError.notFound) {
            try await repo.delete(id: UUID())
        }
    }
}
