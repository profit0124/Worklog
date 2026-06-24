//
//  RepositoryError.swift
//  MyWorkLog
//
//  Repository 계층의 도메인 에러.
//

import Foundation

/// Repository 연산에서 발생하는 에러.
///
/// 영속화 백엔드(SwiftData/외부 DB)에 독립적인 도메인 수준의 에러로,
/// 구현체는 내부 에러를 이 타입으로 변환해 노출한다.
nonisolated public enum RepositoryError: Error, Equatable {
    /// 식별자에 해당하는 엔티티가 존재하지 않음.
    case notFound
    /// 영속화 처리 중 실패. 메시지는 디버깅 용도.
    case persistenceFailed(String)
}
