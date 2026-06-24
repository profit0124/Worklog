//
//  WorkSessionModel.swift
//  MyWorkLog
//
//  근무 세션 영속 모델 (SwiftData). 순수 저장소 역할만 한다.
//

import Foundation
import SwiftData

@Model
nonisolated final class WorkSessionModel {
    @Attribute(.unique) var id: UUID
    /// 참조 근무지 식별자 (관계 대신 스칼라 참조 — 애그리거트 분리 + predicate 단순화).
    var workplaceId: UUID
    var clockInAt: Date
    var clockOutAt: Date?
    var memo: String?
    var createdAt: Date
    var updatedAt: Date

    /// 휴게 구간 목록. 세션 삭제 시 함께 삭제(cascade)된다.
    @Relationship(deleteRule: .cascade, inverse: \BreakIntervalModel.session)
    var breaks: [BreakIntervalModel]

    init(
        id: UUID,
        workplaceId: UUID,
        clockInAt: Date,
        clockOutAt: Date?,
        memo: String?,
        createdAt: Date,
        updatedAt: Date,
        breaks: [BreakIntervalModel] = []
    ) {
        self.id = id
        self.workplaceId = workplaceId
        self.clockInAt = clockInAt
        self.clockOutAt = clockOutAt
        self.memo = memo
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.breaks = breaks
    }
}

// MARK: - Domain 매핑

extension WorkSessionModel {
    func toDomain() -> WorkSession {
        WorkSession(
            id: id,
            workplaceId: workplaceId,
            clockInAt: clockInAt,
            clockOutAt: clockOutAt,
            memo: memo,
            createdAt: createdAt,
            updatedAt: updatedAt,
            breaks: breaks
                .sorted { $0.startedAt < $1.startedAt }
                .map { $0.toDomain() }
        )
    }

    static func make(from entity: WorkSession) -> WorkSessionModel {
        WorkSessionModel(
            id: entity.id,
            workplaceId: entity.workplaceId,
            clockInAt: entity.clockInAt,
            clockOutAt: entity.clockOutAt,
            memo: entity.memo,
            createdAt: entity.createdAt,
            updatedAt: entity.updatedAt,
            breaks: entity.breaks.map { BreakIntervalModel.make(from: $0) }
        )
    }

    func applyScalars(_ entity: WorkSession) {
        workplaceId = entity.workplaceId
        clockInAt = entity.clockInAt
        clockOutAt = entity.clockOutAt
        memo = entity.memo
        updatedAt = entity.updatedAt
    }
}
