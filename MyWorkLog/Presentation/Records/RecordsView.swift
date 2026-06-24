//
//  RecordsView.swift
//  MyWorkLog
//
//  Records 탭. 월별 기록 조회 + 상세 이동 + 수동 추가.
//

import SwiftUI

struct RecordsView: View {
    let container: AppContainer
    @State private var model: RecordsViewModel
    @State private var showAdd = false

    init(container: AppContainer) {
        self.container = container
        _model = State(initialValue: RecordsViewModel(
            workplaceUseCase: container.workplaceUseCase,
            sessionUseCase: container.workSessionUseCase
        ))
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
                RecordDetailView(container: container, session: session)
            }
            .sheet(isPresented: $showAdd) {
                NavigationStack {
                    EditRecordView(container: container, mode: .create) {
                        Task { await model.load() }
                    }
                }
                .presentationBackground(AppColor.background)
            }
        }
        .task {
            await model.load()
            // 기록 추가/수정/삭제 이벤트를 구독해 목록을 다시 로드한다.
            for await event in container.events.stream() {
                if case .sessionsChanged = event {
                    await model.load()
                }
            }
        }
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
