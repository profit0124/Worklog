//
//  AppEvents.swift
//  MyWorkLog
//
//  화면 간 데이터 변경 이벤트 버스 (AsyncStream 기반).
//  변경을 일으킨 쪽이 send하고, 영향을 받는 화면이 stream()을 구독해 재로딩한다.
//

import Foundation

/// 앱 전역 데이터 변경 이벤트.
nonisolated enum AppEvent: Sendable {
    /// 근무지 목록이 변경(추가/삭제)됨.
    case workplacesChanged
    /// 근무 세션이 변경(추가/수정/삭제)됨.
    case sessionsChanged
}

/// AsyncStream 기반 멀티캐스트 이벤트 버스.
///
/// `stream()` 은 호출할 때마다 독립 구독 스트림을 발급한다(여러 화면이 각자 구독 가능).
/// `send(_:)` 는 현재 살아있는 모든 구독자에게 이벤트를 전달한다.
///
/// `@MainActor`: 가변 공유 상태(`continuations`)를 보호하며, 호출자(UI 콜백/`.task`)가
/// 모두 메인 액터라 hop 없이 자연스럽다. 뷰가 관찰하는 프로퍼티가 없으므로 `@Observable` 은 두지 않는다.
@MainActor
final class AppEvents {
    private var continuations: [UUID: AsyncStream<AppEvent>.Continuation] = [:]

    /// 구독 스트림을 발급한다. 구독자의 `.task` 가 종료되면 자동으로 정리된다.
    func stream() -> AsyncStream<AppEvent> {
        AsyncStream { continuation in
            let id = UUID()
            continuations[id] = continuation
            continuation.onTermination = { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.continuations[id] = nil
                }
            }
        }
    }

    /// 모든 구독자에게 이벤트를 방송한다.
    func send(_ event: AppEvent) {
        for continuation in continuations.values {
            continuation.yield(event)
        }
    }
}
