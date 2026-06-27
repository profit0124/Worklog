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
///
/// **예약 재개(프리셋)**: `scheduledEnd` 가 설정된 구간은 그 시각이 되면 *자동 재개*된 것으로 간주한다.
/// 별도 mutation 없이 `effectiveEnd`(파생)로 처리하므로, 앱이 꺼져 있어도 다시 열면 그 시각에 재개된
/// 것으로 일관되게 계산된다(SSOT).
nonisolated public struct BreakInterval: Identifiable, Sendable, Equatable, Hashable {
    public let id: UUID
    public var startedAt: Date
    /// 명시적 종료 시각(수동 재개/퇴근으로 닫힘). 예약 자동 재개로 닫힌 경우엔 비어 있을 수 있다.
    public var endedAt: Date?
    /// 프리셋 휴게의 예약 재개 시각(보통 미래). 이 시각이 지나면 자동 재개로 간주.
    public var scheduledEnd: Date?
    public var note: String?

    public init(
        id: UUID = UUID(),
        startedAt: Date = .now,
        endedAt: Date? = nil,
        scheduledEnd: Date? = nil,
        note: String? = nil
    ) {
        self.id = id
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.scheduledEnd = scheduledEnd
        self.note = note
    }

    /// 실제로 닫힌 종료 시각(아직 진행 중이면 nil).
    ///
    /// 우선순위: 명시적 `endedAt`(수동 재개/조기종료) > 이미 지나간 `scheduledEnd`(예약 자동 재개).
    public var effectiveEnd: Date? {
        if let endedAt { return endedAt }
        if let scheduledEnd, Date.now >= scheduledEnd { return scheduledEnd }
        return nil
    }

    /// 휴게가 진행 중인지 여부(아직 닫히지 않음 → PAUSED).
    public var isOngoing: Bool { effectiveEnd == nil }

    /// 예약 재개가 걸린(자동 종료 예정) 진행 중 휴게인지.
    public var isScheduled: Bool { endedAt == nil && scheduledEnd != nil }

    /// 휴게 지속 시간. 진행 중이면 현재 시각 기준.
    public var duration: TimeInterval {
        (effectiveEnd ?? .now).timeIntervalSince(startedAt)
    }
}
