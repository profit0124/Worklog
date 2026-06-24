//
//  WorkSessionStatus.swift
//  MyWorkLog
//
//  근무 세션의 진행 상태 (Domain 값 타입).
//

import Foundation

/// 근무 세션의 생명주기 상태.
///
/// 저장값이 아니라 `WorkSession.clockOutAt`/`breaks` 로부터 계산되는 파생 상태다.
/// - ready: 진행 중 세션 없음(출근 전). 세션 자체에는 존재하지 않는, Home 카드 레벨 개념.
/// - active: 출근하여 근무 중 (휴게 아님)
/// - paused: 일시정지(휴게) 상태 — 진행 중 휴게가 있음
/// - completed: 퇴근 완료 — clockOutAt 이 채워짐
nonisolated public enum WorkSessionStatus: String, Codable, Sendable, CaseIterable {
    case ready
    case active
    case paused
    case completed
}
