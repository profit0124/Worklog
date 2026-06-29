//
//  WorkplaceCreateViewModel.swift
//  MyWorkLog
//
//  근무지 생성 화면 로직.
//

import Foundation
import WorkLogKit

@MainActor
@Observable
final class WorkplaceCreateViewModel {
    var name: String = ""
    var address: String = ""
    private(set) var isSaving = false
    var errorMessage: String?

    private let useCase: WorkplaceUseCase
    private let events: AppEventBus

    init(useCase: WorkplaceUseCase, events: AppEventBus) {
        self.useCase = useCase
        self.events = events
    }

    var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isSaving
    }

    /// 저장 성공 시 true 반환.
    func save() async -> Bool {
        guard canSave else { return false }
        isSaving = true
        errorMessage = nil
        defer { isSaving = false }
        do {
            _ = try await useCase.createWorkplace(
                name: name,
                address: address.isEmpty ? nil : address,
                latitude: nil,
                longitude: nil
            )
            events.send(.workplacesChanged)
            return true
        } catch {
            errorMessage = "근무지 저장에 실패했습니다."
            return false
        }
    }
}
