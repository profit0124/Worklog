//
//  WorkplaceListViewModel.swift
//  MyWorkLog
//
//  근무지 관리(목록/삭제) 로직.
//

import Foundation

@MainActor
@Observable
final class WorkplaceListViewModel {
    private(set) var workplaces: [Workplace] = []
    var errorMessage: String?

    private let useCase: WorkplaceUseCase

    init(useCase: WorkplaceUseCase) {
        self.useCase = useCase
    }

    func load() async {
        do {
            workplaces = try await useCase.fetchWorkplaces()
        } catch {
            errorMessage = "근무지 목록을 불러오지 못했습니다."
        }
    }

    func delete(_ workplace: Workplace) async {
        do {
            try await useCase.deleteWorkplace(id: workplace.id)
            await load()
        } catch {
            errorMessage = "삭제에 실패했습니다."
        }
    }
}
