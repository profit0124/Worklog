//
//  WorkSession.swift
//  MyWorkLog
//
//  근무 세션(출근~퇴근) — Domain 애그리거트 루트 (Sendable 값 타입).
//

import Foundation

/// 출근부터 퇴근까지의 단일 근무 세션.
///
/// 휴게 구간(`breaks`)을 자식으로 포함하는 애그리거트 루트이며,
/// 근무지는 `workplaceId` 로 참조만 한다(애그리거트 분리).
///
/// 상태(`status`)와 휴게시간은 **저장하지 않는다.** `clockOutAt` 과 `breaks` 가
/// 유일한 진실의 원천(SSOT)이며, 모든 파생값은 이로부터 계산한다 → 모순 레코드 불가능.
nonisolated public struct WorkSession: Identifiable, Sendable, Equatable, Hashable {
    public let id: UUID
    /// 참조하는 근무지 식별자 (필수).
    public var workplaceId: UUID
    public var clockInAt: Date
    public var clockOutAt: Date?
    public var memo: String?
    public var createdAt: Date
    public var updatedAt: Date
    public var breaks: [BreakInterval]

    public init(
        id: UUID = UUID(),
        workplaceId: UUID,
        clockInAt: Date = .now,
        clockOutAt: Date? = nil,
        memo: String? = nil,
        createdAt: Date = .now,
        updatedAt: Date = .now,
        breaks: [BreakInterval] = []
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

// MARK: - 계산 프로퍼티

nonisolated public extension WorkSession {
    /// 현재 상태 — 저장값이 아니라 `clockOutAt` 과 `breaks` 로부터 계산한다.
    ///
    /// 영속 세션은 `.ready` 가 될 수 없다(세션이 존재하면 최소 active).
    /// `.ready` 는 "진행 중 세션 없음"을 뜻하는 Home 카드 레벨 개념이다.
    var status: WorkSessionStatus {
        if clockOutAt != nil { return .completed }
        if ongoingBreak != nil { return .paused }
        return .active
    }

    /// 진행 중인(아직 재개되지 않은) 휴게 구간.
    var ongoingBreak: BreakInterval? {
        breaks.first { $0.isOngoing }
    }

    /// 출근~퇴근(또는 현재 시각)까지의 총 경과 시간.
    var totalDuration: TimeInterval {
        (clockOutAt ?? .now).timeIntervalSince(clockInAt)
    }

    /// 휴게 시간 합계.
    var breakDuration: TimeInterval {
        breaks.reduce(0) { $0 + $1.duration }
    }

    /// 실제 근무 시간 (총 시간 - 휴게 시간). 음수 방지.
    var workedDuration: TimeInterval {
        max(0, totalDuration - breakDuration)
    }

    /// 진행 중(출근~퇴근 전) 세션인지.
    var isInProgress: Bool {
        clockOutAt == nil
    }
}

// MARK: - 상태 전이 (도메인 로직)

nonisolated public extension WorkSession {
    /// 근무를 일시정지한다. (active → paused) 진행 중 휴게를 추가하면 status가 따라온다.
    mutating func pause(at date: Date = .now) {
        guard status == .active else { return }
        breaks.append(BreakInterval(startedAt: date))
        updatedAt = date
    }

    /// 일시정지된 근무를 재개한다. (paused → active) 진행 중 휴게를 종료하면 status가 따라온다.
    mutating func resume(at date: Date = .now) {
        guard status == .paused else { return }
        if let index = breaks.firstIndex(where: { $0.isOngoing }) {
            breaks[index].endedAt = date
        }
        updatedAt = date
    }

    /// 예약 재개가 걸린 휴게를 지금 시작한다. (active → paused)
    ///
    /// 점심·저녁 같은 프리셋을 원탭으로 시작할 때 사용한다. 지금(`date`)부터 휴게가 시작되고
    /// `date + minutes`에 자동 재개가 예약된다. 예약 시각 전에는 PAUSED, 지나면 자동으로 ACTIVE가
    /// 된다(파생). `[재개]`로 더 일찍 종료할 수도 있다.
    mutating func startScheduledBreak(minutes: Int, note: String? = nil, at date: Date = .now) {
        guard status == .active, minutes > 0 else { return }
        breaks.append(BreakInterval(
            startedAt: date,
            endedAt: nil,
            scheduledEnd: date.addingTimeInterval(TimeInterval(minutes) * 60),
            note: note
        ))
        updatedAt = date
    }

    /// 퇴근 처리한다. 진행 중 휴게가 있으면 함께 종료한다. clockOutAt 설정으로 status는 completed가 된다.
    mutating func clockOut(at date: Date = .now) {
        guard clockOutAt == nil else { return }
        if let index = breaks.firstIndex(where: { $0.isOngoing }) {
            breaks[index].endedAt = date
        }
        clockOutAt = date
        updatedAt = date
    }
}
