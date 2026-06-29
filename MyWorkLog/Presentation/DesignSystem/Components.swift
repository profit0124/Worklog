//
//  Components.swift
//  MyWorkLog
//
//  공통 UI 컴포넌트 (네온/터미널 톤).
//

import SwiftUI
import WorkLogKit

/// 네온 외곽선 액션 버튼.
struct NeonButton: View {
    let title: String
    var accent: Color = AppColor.primary
    var filled: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(.subheadline, design: .monospaced).weight(.bold))
                .tracking(2)
                .foregroundStyle(filled ? AppColor.background : accent)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(filled ? accent : Color.clear)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(accent, lineWidth: 1.5)
                )
                .shadow(color: accent.opacity(0.5), radius: filled ? 12 : 6)
                .contentShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
    }
}

/// 터미널 스타일 라벨(섹션 헤더).
struct TerminalLabel: View {
    let text: String
    var accent: Color = AppColor.textSecondary

    var body: some View {
        Text(text)
            .font(.system(.caption, design: .monospaced).weight(.semibold))
            .tracking(3)
            .foregroundStyle(accent)
    }
}

extension View {
    /// 카드/패널 배경(어두운 표면 + 헤어라인).
    func panelBackground(corner: CGFloat = 14) -> some View {
        self
            .background(
                RoundedRectangle(cornerRadius: corner)
                    .fill(AppColor.surfaceElevated)
            )
            .overlay(
                RoundedRectangle(cornerRadius: corner)
                    .stroke(AppColor.hairline, lineWidth: 1)
            )
    }

    /// 입력 필드 다크 스타일.
    func terminalField() -> some View {
        self
            .font(.system(.body, design: .monospaced))
            .foregroundStyle(AppColor.textPrimary)
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(AppColor.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(AppColor.hairline, lineWidth: 1)
            )
    }
}
