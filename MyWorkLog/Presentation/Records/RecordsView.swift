//
//  RecordsView.swift
//  MyWorkLog
//
//  Records 탭. 월별 기록 조회 + 상세 이동 + 수동 추가.
//

import SwiftUI
import WorkLogKit

struct RecordsView: View {
    @State private var model: RecordsViewModel
    /// 자식 화면 VM 빌더 — App 계층이 주입한다(View는 use case를 모른다).
    private let makeDetailModel: (WorkSession) -> RecordDetailViewModel
    private let makeEditModel: (EditRecordMode) -> EditRecordViewModel
    @State private var showAdd = false

    init(
        model: RecordsViewModel,
        makeDetailModel: @escaping (WorkSession) -> RecordDetailViewModel,
        makeEditModel: @escaping (EditRecordMode) -> EditRecordViewModel
    ) {
        _model = State(initialValue: model)
        self.makeDetailModel = makeDetailModel
        self.makeEditModel = makeEditModel
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppColor.background.ignoresSafeArea()

                VStack(spacing: 0) {
                    monthBar
                    if model.sessions.isEmpty {
                        Spacer()
                        TerminalLabel(text: "NO RECORD", accent: AppColor.textSecondary)
                        Spacer()
                    } else {
                        list
                    }
                }
            }
            .navigationTitle("RECORDS")
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showAdd = true } label: {
                        Image(systemName: "plus").foregroundStyle(AppColor.primary)
                    }
                }
            }
            .navigationDestination(for: WorkSession.self) { session in
                RecordDetailView(model: makeDetailModel(session), makeEditModel: makeEditModel)
            }
            .sheet(isPresented: $showAdd) {
                NavigationStack {
                    // 추가 후 reload는 이벤트 버스 구독(model.observe)이 담당 — 직접 호출 중복 제거.
                    EditRecordView(model: makeEditModel(.create))
                }
                .presentationBackground(AppColor.background)
            }
        }
        // 초기 로드 + 세션 변경 이벤트 구독. .task가 observe를 직접 await하므로 화면이 사라지면 구독도 취소된다.
        .task { await model.observe() }
    }

    private var monthBar: some View {
        HStack {
            Button { Task { await model.previousMonth() } } label: {
                Image(systemName: "chevron.left").foregroundStyle(AppColor.textSecondary)
            }
            Spacer()
            Text(model.monthTitle)
                .font(.system(.headline, design: .monospaced).weight(.bold))
                .monospacedDigit()
                .foregroundStyle(AppColor.textPrimary)
            Spacer()
            Button { Task { await model.nextMonth() } } label: {
                Image(systemName: "chevron.right").foregroundStyle(AppColor.textSecondary)
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 14)
    }

    private var list: some View {
        ScrollView {
            VStack(spacing: 10) {
                ForEach(model.sessions) { session in
                    NavigationLink(value: session) {
                        row(session)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(20)
        }
    }

    private func row(_ session: WorkSession) -> some View {
        HStack(spacing: 16) {
            Text(TimeFormat.dayOfMonth(session.clockInAt))
                .font(.system(.title, design: .monospaced).weight(.heavy))
                .monospacedDigit()
                .foregroundStyle(AppColor.primary)
                .frame(width: 44)

            VStack(alignment: .leading, spacing: 4) {
                Text(model.workplaceName(for: session))
                    .font(.system(.subheadline, design: .monospaced).weight(.semibold))
                    .foregroundStyle(AppColor.textPrimary)
                Text(session.status.displayLabel)
                    .font(.system(.caption, design: .monospaced))
                    .tracking(2)
                    .foregroundStyle(session.status.accentColor)
            }

            Spacer()

            Text(TimeFormat.durationHM(session.workedDuration))
                .font(.system(.body, design: .monospaced).weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(AppColor.textPrimary)
        }
        .padding(16)
        .panelBackground()
    }
}
