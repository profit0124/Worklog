//
//  BreakInterval.swift
//  MyWorkLog
//
//  휴게(일시정지) 구간 — Domain 엔티티 (Sendable 값 타입).
//

import Foundation

/// 근무 세션 내의 단일 휴게 구간 (일시정지~재개).
///
/// 일시정지 시 `endedAt == nil` 인 구간이 만들어지고, 재개 시 `endedAt` 이 채워진다.
/// `WorkSession` 애그리거트의 일부로만 존재한다(독립 Repository 없음).
nonisolated public struct BreakInterval: Identifiable, Sendable, Equatable, Hashable {
    public let id: UUID
    public var startedAt: Date
    public var endedAt: Date?
    public var note: String?

    public init(
        id: UUID = UUID(),
        startedAt: Date = .now,
        endedAt: Date? = nil,
        note: String? = nil
    ) {
        self.id = id
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.note = note
    }

    /// 휴게가 진행 중인지 여부.
    public var isOngoing: Bool { endedAt == nil }

    /// 휴게 지속 시간. 진행 중이면 현재 시각 기준.
    public var duration: TimeInterval {
        (endedAt ?? .now).timeIntervalSince(startedAt)
    }
}
