//
//  AppEventBus.swift
//  MyWorkLog
//
//  계층 간 공유 계약(Shared). 화면 간 데이터 변경 이벤트의 타입과 버스 추상화.
//  Feature는 App(구현체)이 아니라 이 추상화에만 의존한다.
//

import Foundation
import WorkLogKit

/// 앱 전역 데이터 변경 이벤트.
nonisolated enum AppEvent: Sendable {
    /// 근무지 목록이 변경(추가/삭제)됨.
    case workplacesChanged
    /// 근무 세션이 변경(추가/수정/삭제)됨.
    case sessionsChanged
}

/// 화면 간 변경 알림 버스의 추상화.
///
/// 변경을 일으킨 쪽이 `send`하고, 영향을 받는 화면이 `stream()`을 구독해 재로딩한다.
/// 구현체(`AppEvents`)는 App 계층에 두고, Feature에는 이 프로토콜만 주입한다.
@MainActor
protocol AppEventBus {
    /// 독립 구독 스트림을 발급한다.
    func stream() -> AsyncStream<AppEvent>
    /// 모든 구독자에게 이벤트를 방송한다.
    func send(_ event: AppEvent)
}
