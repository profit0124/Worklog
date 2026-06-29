//
//  RecordDetailView.swift
//  MyWorkLog
//
//  근무기록 상세. 정보 표시 + 수정/삭제.
//

import SwiftUI
import WorkLogKit

struct RecordDetailView: View {
    @State private var model: RecordDetailViewModel
    /// 편집 화면 VM 빌더 — App 계층이 주입한다(View는 use case를 모른다).
    private let makeEditModel: (EditRecordMode) -> EditRecordViewModel
    @State private var showEdit = false
    @State private var showDeleteConfirm = false
    @Environment(\.dismiss) private var dismiss

    init(model: RecordDetailViewModel, makeEditModel: @escaping (EditRecordMode) -> EditRecordViewModel) {
        _model = State(initialValue: model)
        self.makeEditModel = makeEditModel
    }

    var body: some View {
        ZStack {
            AppColor.background.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header

                    VStack(spacing: 0) {
                        infoRow("WORKPLACE", model.workplaceName)
                        divider
                        infoRow("CLOCK IN", TimeFormat.clock(model.session.clockInAt))
                        divider
                        infoRow("CLOCK OUT", model.session.clockOutAt.map(TimeFormat.clock) ?? "--:--")
                        divider
                        infoRow("BREAK", TimeFormat.durationHM(model.session.breakDuration))
                        divider
                        infoRow("TOTAL WORKED", TimeFormat.durationHM(model.session.workedDuration))
                    }
                    .panelBackground()

                    if !model.session.breaks.isEmpty {
                        breakBreakdown
                    }

                    NeonButton(title: "수정", accent: AppColor.primary) { showEdit = true }
                    NeonButton(title: "삭제", accent: AppColor.danger) { showDeleteConfirm = true }
                }
                .padding(20)
            }
        }
        .navigationTitle("RECORD DETAIL")
        .toolbarTitleDisplayMode(.inline)
        .task { await model.load() }
        .sheet(isPresented: $showEdit) {
            NavigationStack {
                // 상세는 스트림을 구독하지 않으므로 수정 후 자기 자신을 onSaved로 갱신한다.
                EditRecordView(model: makeEditModel(.edit(model.session))) {
                    Task { await model.load() }
                }
            }
            .presentationBackground(AppColor.background)
        }
        .confirmationDialog("이 기록을 삭제할까요?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("삭제", role: .destructive) {
                Task {
                    if await model.delete() {
                        dismiss()
                    }
                }
            }
            Button("취소", role: .cancel) {}
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            TerminalLabel(text: "CLASSIFIED RECORD", accent: AppColor.primary)
            Text(model.session.status.displayLabel)
                .font(.system(.title2, design: .monospaced).weight(.heavy))
                .foregroundStyle(model.session.status.accentColor)
        }
    }

    /// 휴게 구간별 내역(시작~종료, 라벨, 시간).
    private var breakBreakdown: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                TerminalLabel(text: "BREAK LOG", accent: AppColor.pause)
                Spacer()
            }
            .padding(16)
            ForEach(Array(model.session.breaks.sorted { $0.startedAt < $1.startedAt }.enumerated()), id: \.element.id) { index, interval in
                if index > 0 { divider }
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(TimeFormat.clock(interval.startedAt)) ~ \(interval.effectiveEnd.map(TimeFormat.clock) ?? "진행 중")")
                            .font(.system(.body, design: .monospaced).weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(AppColor.textPrimary)
                        if let note = interval.note, !note.isEmpty {
                            Text(note)
                                .font(.system(.caption, design: .monospaced))
                                .foregroundStyle(AppColor.textSecondary)
                        }
                    }
                    Spacer()
                    Text(TimeFormat.durationHM(interval.duration))
                        .font(.system(.body, design: .monospaced).weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(AppColor.pause)
                }
                .padding(16)
            }
        }
        .panelBackground()
    }

    private func infoRow(_ title: String, _ value: String) -> some View {
        HStack {
            TerminalLabel(text: title)
            Spacer()
            Text(value)
                .font(.system(.body, design: .monospaced).weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(AppColor.textPrimary)
        }
        .padding(16)
    }

    private var divider: some View {
        Rectangle().fill(AppColor.hairline).frame(height: 1)
    }
}
