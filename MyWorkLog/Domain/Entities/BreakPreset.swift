//
//  BreakPreset.swift
//  MyWorkLog
//
//  근무지별 휴게 프리셋 — Domain 엔티티 (Sendable 값 타입).
//

import Foundation

/// 근무지에 등록된 고정 휴게 프리셋 (예: 점심 60분, 저녁 30분).
///
/// Home에서 근무중일 때 원탭으로 고정 시간 휴게를 기록하는 데 쓰인다.
/// `Workplace` 애그리거트의 일부로만 존재한다(독립 Repository 없음).
nonisolated public struct BreakPreset: Identifiable, Sendable, Equatable, Hashable {
    public let id: UUID
    public var name: String
    /// 고정 휴게 시간(분).
    public var minutes: Int

    public init(
        id: UUID = UUID(),
        name: String,
        minutes: Int
    ) {
        self.id = id
        self.name = name
        self.minutes = minutes
    }
}
