//
//  WorkplaceListViewModelTests.swift
//  MyWorkLogTests
//
//  근무지 목록의 이벤트 구독(observe) 검증.
//  ※ Feature 테스트: 가짜 UseCase + 실제 AppEvents로 ViewModel만 검증(Domain/Data 비의존).
//

import Testing
import Foundation
@testable import MyWorkLog
@testable import WorkLogKit

@MainActor
@Suite("WorkplaceListViewModel observe")
struct WorkplaceListViewModelTests {

    private func makeModel() -> (WorkplaceListViewModel, WorkplaceUseCase, AppEvents) {
        let useCase = FakeWorkplaceUseCase()
        let events = AppEvents()
        let model = WorkplaceListViewModel(useCase: useCase, events: events)
        return (model, useCase, events)
    }

    /// 조건이 참이 될 때까지(또는 타임아웃까지) 폴링한다.
    private func waitUntil(
        timeout: Duration = .seconds(2),
        _ condition: @MainActor () -> Bool
    ) async throws {
        let deadline = ContinuousClock.now + timeout
        while !condition() {
            if ContinuousClock.now > deadline { throw WaitTimeout() }
            try await Task.sleep(for: .milliseconds(5))
        }
    }

    private struct WaitTimeout: Error {}

    @Test("observe: workplacesChanged 이벤트를 받으면 목록을 다시 로드한다")
    func reloadsOnWorkplacesChangedEvent() async throws {
        let (model, useCase, events) = makeModel()

        let task = Task { await model.observe() }
        defer { task.cancel() }

        // 초기 load 완료: 비어 있음.
        try await waitUntil { model.workplaces.isEmpty }

        // 외부에서 근무지가 추가되고 이벤트가 발행되면 observe가 목록을 갱신해야 한다.
        _ = try await useCase.createWorkplace(name: "강남", address: nil, latitude: nil, longitude: nil)
        events.send(.workplacesChanged)

        try await waitUntil { model.workplaces.contains { $0.name == "강남" } }
    }
}
