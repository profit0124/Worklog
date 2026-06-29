//
//  EditRecordViewModel.swift
//  MyWorkLog
//
//  근무기록 추가/수정 로직.
//

import Foundation
import WorkLogKit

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
    var breaks: [BreakInterval]
    var memo: String
    var errorMessage: String?
    private(set) var isSaving = false

    let isEditing: Bool
    private let editingSession: WorkSession?
    private let workplaceUseCase: WorkplaceUseCase
    private let sessionUseCase: WorkSessionUseCase
    private let events: AppEventBus

    init(mode: EditRecordMode, workplaceUseCase: WorkplaceUseCase, sessionUseCase: WorkSessionUseCase, events: AppEventBus) {
        self.workplaceUseCase = workplaceUseCase
        self.sessionUseCase = sessionUseCase
        self.events = events

        switch mode {
        case .create:
            isEditing = false
            editingSession = nil
            clockInAt = .now
            hasClockOut = true
            clockOutAt = .now
            breaks = []
            memo = ""
        case let .edit(session):
            isEditing = true
            editingSession = session
            selectedWorkplaceId = session.workplaceId
            clockInAt = session.clockInAt
            hasClockOut = session.clockOutAt != nil
            clockOutAt = session.clockOutAt ?? .now
            // 이미 끝난(자동 재개 포함) 휴게만 구체 구간으로 정규화한다.
            // 아직 진행 중인 예약 휴게는 원본 scheduledEnd를 보존해야 자동 재개가 유지된다.
            breaks = session.breaks
                .sorted { $0.startedAt < $1.startedAt }
                .map { interval in
                    guard let end = interval.effectiveEnd else { return interval } // 진행 중 → 원본 보존
                    return BreakInterval(
                        id: interval.id,
                        startedAt: interval.startedAt,
                        endedAt: end,
                        scheduledEnd: nil,
                        note: interval.note
                    )
                }
            memo = session.memo ?? ""
        }
    }

    /// 근무 구간의 상한(퇴근 시각, 미포함 시 현재).
    private var workUpperBound: Date {
        hasClockOut ? clockOutAt : .now
    }

    /// 새 휴게 구간을 추가한다. 기본값을 근무 구간 안에 두어 검증을 통과하도록 클램프한다.
    func addBreak() {
        let lastEnd = breaks.map { $0.endedAt ?? $0.startedAt }.max()
        let start = max(lastEnd ?? clockInAt, clockInAt)
        let end = min(start.addingTimeInterval(60 * 60), max(start, workUpperBound))
        breaks.append(BreakInterval(startedAt: start, endedAt: end, note: nil))
    }

    func removeBreak(_ break_: BreakInterval) {
        breaks.removeAll { $0.id == break_.id }
    }

    /// 저장 시 휴게가 실제로 닫힐 종료 시각(검증·정규화 공용).
    ///
    /// - 명시 종료(`endedAt`)가 있으면 그대로.
    /// - 퇴근 기록을 포함(완료)하면: 예약 휴게는 `scheduledEnd`에 자동 재개되므로 퇴근보다 빠르면 그 시각,
    ///   늦으면 퇴근 시각에 닫는다 → `min(scheduledEnd, clockOutAt)`. 예약이 없으면 퇴근 시각.
    /// - 진행 중이면 예약 시각(자동 재개) 또는 현재 시각까지로 본다.
    private func resolvedEnd(of interval: BreakInterval) -> Date {
        if let endedAt = interval.endedAt { return endedAt }
        if hasClockOut {
            if let scheduled = interval.scheduledEnd { return min(scheduled, clockOutAt) }
            return clockOutAt
        }
        return interval.scheduledEnd ?? .now
    }

    /// 휴게 구간 유효성 메시지(없으면 nil). 근무 구간 내부 + 비중첩을 보장한다.
    var breakValidationError: String? {
        let sorted = breaks.sorted { $0.startedAt < $1.startedAt }
        var previousEnd: Date?
        for interval in sorted {
            let end = resolvedEnd(of: interval)
            if end < interval.startedAt {
                return "휴게 종료가 시작보다 빠릅니다."
            }
            if interval.startedAt < clockInAt {
                return "휴게는 근무 시작 이후여야 합니다."
            }
            // 완료(퇴근) 기록일 때만 상한(퇴근 시각)을 강제한다. 진행 중 예약 휴게는 미래로 열려 있을 수 있다.
            if hasClockOut, end > clockOutAt {
                return "휴게는 퇴근 시간 안에 있어야 합니다."
            }
            if let previousEnd, interval.startedAt < previousEnd {
                return "휴게 구간이 서로 겹칩니다."
            }
            previousEnd = end
        }
        return nil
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
        if breakValidationError != nil { return false }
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
        // 실제 휴게 구간을 보존하되, 완료(퇴근) 저장 시 미종료 휴게는 퇴근 시각에 닫는다.
        // → 완료 기록에 진행 중 휴게가 남아 휴게시간이 .now로 무한 증가하는 것을 방지.
        let normalizedBreaks = breaks.map { interval -> BreakInterval in
            var copy = interval
            copy.note = interval.note?.trimmingCharacters(in: .whitespacesAndNewlines)
            if copy.note?.isEmpty == true { copy.note = nil }
            if clockOut != nil, copy.endedAt == nil {
                // 예약 휴게는 scheduledEnd에 자동 재개됨 → min(scheduledEnd, 퇴근시각)에 닫는다.
                copy.endedAt = resolvedEnd(of: copy)
                copy.scheduledEnd = nil
            }
            return copy
        }

        let session = WorkSession(
            id: editingSession?.id ?? UUID(),
            workplaceId: workplaceId,
            clockInAt: clockInAt,
            clockOutAt: clockOut,
            memo: memo.isEmpty ? nil : memo,
            createdAt: editingSession?.createdAt ?? .now,
            updatedAt: .now,
            breaks: normalizedBreaks
        )

        do {
            if isEditing {
                try await sessionUseCase.updateSession(session)
            } else {
                try await sessionUseCase.addManualSession(session)
            }
            // 변경 사실을 발행 — 구독 중인 화면(Records/Home)이 재로딩한다.
            events.send(.sessionsChanged)
            return true
        } catch {
            errorMessage = "저장에 실패했습니다."
            return false
        }
    }
}
