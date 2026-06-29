//
//  BreakIntervalModel.swift
//  MyWorkLog
//
//  휴게 구간 영속 모델 (SwiftData). 순수 저장소 역할만 한다.
//

import Foundation
import SwiftData

@Model
nonisolated final class BreakIntervalModel {
    @Attribute(.unique) var id: UUID
    var startedAt: Date
    var endedAt: Date?
    /// 프리셋 휴게의 예약 재개 시각(자동 재개). 일반 일시정지는 nil.
    var scheduledEnd: Date?
    var note: String?

    /// 소속 세션. 세션 삭제 시 함께 삭제(cascade)된다.
    var session: WorkSessionModel?

    init(
        id: UUID,
        startedAt: Date,
        endedAt: Date?,
        scheduledEnd: Date?,
        note: String?,
        session: WorkSessionModel? = nil
    ) {
        self.id = id
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.scheduledEnd = scheduledEnd
        self.note = note
        self.session = session
    }
}

// MARK: - Domain 매핑

extension BreakIntervalModel {
    func toDomain() -> BreakInterval {
        BreakInterval(
            id: id,
            startedAt: startedAt,
            endedAt: endedAt,
            scheduledEnd: scheduledEnd,
            note: note
        )
    }

    static func make(from entity: BreakInterval) -> BreakIntervalModel {
        BreakIntervalModel(
            id: entity.id,
            startedAt: entity.startedAt,
            endedAt: entity.endedAt,
            scheduledEnd: entity.scheduledEnd,
            note: entity.note
        )
    }

    func apply(_ entity: BreakInterval) {
        startedAt = entity.startedAt
        endedAt = entity.endedAt
        scheduledEnd = entity.scheduledEnd
        note = entity.note
    }
}
