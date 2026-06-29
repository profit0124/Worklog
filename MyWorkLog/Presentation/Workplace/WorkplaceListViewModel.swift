//
//  WorkplaceListViewModel.swift
//  MyWorkLog
//
//  근무지 관리(목록/삭제) 로직.
//

import Foundation
import WorkLogKit

@MainActor
@Observable
final class WorkplaceListViewModel {
    private(set) var workplaces: [Workplace] = []
    var errorMessage: String?

    private let useCase: WorkplaceUseCase
    private let events: AppEventBus

    init(useCase: WorkplaceUseCase, events: AppEventBus) {
        self.useCase = useCase
        self.events = events
    }

    /// 초기 로드 후 근무지 변경 이벤트를 구독해 목록을 재로딩한다. 구독 수명은 호출측 `.task`가 관리한다.
    func observe() async {
        await load()
        for await event in events.stream() {
            if case .workplacesChanged = event { await load() }
        }
    }

    func load() async {
        do {
            workplaces = try await useCase.fetchWorkplaces()
        } catch {
            errorMessage = "근무지 목록을 불러오지 못했습니다."
        }
    }

    /// 삭제 성공 시 true. 변경 이벤트를 발행하면 observe가 목록을 재로딩한다.
    func delete(_ workplace: Workplace) async -> Bool {
        do {
            try await useCase.deleteWorkplace(id: workplace.id)
            events.send(.workplacesChanged)
            return true
        } catch {
            errorMessage = "삭제에 실패했습니다."
            return false
        }
    }
}
