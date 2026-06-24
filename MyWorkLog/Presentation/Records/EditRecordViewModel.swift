//
//  EditRecordViewModel.swift
//  MyWorkLog
//
//  근무기록 추가/수정 로직.
//

import Foundation

enum EditRecordMode {
    case create
    case edit(WorkSession)
}

@MainActor
@Observable
final class EditRecordViewModel {
    var workplaces: [Workplace] = []
    var selectedWorkplaceId: UUID?
    var clockInAt: Date
    var hasClockOut: Bool
    var clockOutAt: Date
    var breakMinutes: Int
    var memo: String
    var errorMessage: String?
    private(set) var isSaving = false

    let isEditing: Bool
    private let editingSession: WorkSession?
    private let workplaceUseCase: WorkplaceUseCase
    private let sessionUseCase: WorkSessionUseCase

    init(mode: EditRecordMode, workplaceUseCase: WorkplaceUseCase, sessionUseCase: WorkSessionUseCase) {
        self.workplaceUseCase = workplaceUseCase
        self.sessionUseCase = sessionUseCase

        switch mode {
        case .create:
            isEditing = false
            editingSession = nil
            clockInAt = .now
            hasClockOut = true
            clockOutAt = .now
            breakMinutes = 0
            memo = ""
        case let .edit(session):
            isEditing = true
            editingSession = session
            selectedWorkplaceId = session.workplaceId
            clockInAt = session.clockInAt
            hasClockOut = session.clockOutAt != nil
            clockOutAt = session.clockOutAt ?? .now
            breakMinutes = Int(session.breakDuration / 60)
            memo = session.memo ?? ""
        }
    }

    func load() async {
        do {
            workplaces = try await workplaceUseCase.fetchWorkplaces()
            if selectedWorkplaceId == nil {
                selectedWorkplaceId = workplaces.first?.id
            }
        } catch {
            errorMessage = "근무지 목록을 불러오지 못했습니다."
        }
    }

    var canSave: Bool {
        guard selectedWorkplaceId != nil, !isSaving else { return false }
        if hasClockOut && clockOutAt < clockInAt { return false }
        return true
    }

    /// 저장 성공 시 true.
    func save() async -> Bool {
        guard canSave, let workplaceId = selectedWorkplaceId else { return false }
        isSaving = true
        errorMessage = nil
        defer { isSaving = false }

        // clockOut 유무가 곧 completed/active 를 결정한다(status는 파생값).
        let clockOut: Date? = hasClockOut ? clockOutAt : nil
        // 휴게는 단일 합산 구간으로 정규화 (총 휴게시간 보존).
        var breaks: [BreakInterval] = []
        if breakMinutes > 0 {
            let end = clockInAt.addingTimeInterval(TimeInterval(breakMinutes) * 60)
            breaks = [BreakInterval(startedAt: clockInAt, endedAt: end)]
        }

        let session = WorkSession(
            id: editingSession?.id ?? UUID(),
            workplaceId: workplaceId,
            clockInAt: clockInAt,
            clockOutAt: clockOut,
            memo: memo.isEmpty ? nil : memo,
            createdAt: editingSession?.createdAt ?? .now,
            updatedAt: .now,
            breaks: breaks
        )

        do {
            if isEditing {
                try await sessionUseCase.updateSession(session)
            } else {
                try await sessionUseCase.addManualSession(session)
            }
            return true
        } catch {
            errorMessage = "저장에 실패했습니다."
            return false
        }
    }
}
