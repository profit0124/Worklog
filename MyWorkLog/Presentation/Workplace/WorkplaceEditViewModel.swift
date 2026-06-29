//
//  WorkplaceEditViewModel.swift
//  MyWorkLog
//
//  근무지 수정 화면 로직(이름/주소/휴게 프리셋 관리).
//

import Foundation
import WorkLogKit

@MainActor
@Observable
final class WorkplaceEditViewModel {
    var name: String
    var address: String
    var presets: [BreakPreset]
    private(set) var isSaving = false
    var errorMessage: String?

    private let original: Workplace
    private let useCase: WorkplaceUseCase
    private let events: AppEventBus

    init(workplace: Workplace, useCase: WorkplaceUseCase, events: AppEventBus) {
        self.original = workplace
        self.useCase = useCase
        self.events = events
        self.name = workplace.name
        self.address = workplace.address ?? ""
        self.presets = workplace.breakPresets
    }

    var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !presets.contains { $0.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            && !presets.contains { $0.minutes <= 0 }
            && !isSaving
    }

    /// 새 휴게 프리셋을 추가한다.
    func addPreset() {
        presets.append(BreakPreset(name: "점심", minutes: 60))
    }

    func removePreset(_ preset: BreakPreset) {
        presets.removeAll { $0.id == preset.id }
    }

    /// 저장 성공 시 true 반환.
    func save() async -> Bool {
        guard canSave else { return false }
        isSaving = true
        errorMessage = nil
        defer { isSaving = false }

        let normalizedPresets = presets.map { preset -> BreakPreset in
            var copy = preset
            copy.name = preset.name.trimmingCharacters(in: .whitespacesAndNewlines)
            return copy
        }
        var updated = original
        updated.name = name
        updated.address = address.isEmpty ? nil : address
        updated.breakPresets = normalizedPresets

        do {
            try await useCase.updateWorkplace(updated)
            events.send(.workplacesChanged)
            return true
        } catch {
            errorMessage = "근무지 저장에 실패했습니다."
            return false
        }
    }
}
