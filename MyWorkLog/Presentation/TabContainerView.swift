//
//  TabContainerView.swift
//  MyWorkLog
//
//  메인 탭 컨테이너 (Home / Records / Workplace).
//

import SwiftUI
import WorkLogKit

struct TabContainerView: View {
    let container: AppContainer

    var body: some View {
        TabView {
            HomeView(
                model: container.makeHomeViewModel(),
                // cross-feature 화면 조립은 App 계층이 담당(Home은 Records 타입을 모른다).
                recordDetail: { session in
                    AnyView(RecordDetailView(
                        model: container.makeRecordDetailViewModel(session: session),
                        makeEditModel: container.makeEditRecordViewModel
                    ))
                }
            )
            .tabItem { Label("HOME", systemImage: "bolt.fill") }

            RecordsView(
                model: container.makeRecordsViewModel(),
                makeDetailModel: container.makeRecordDetailViewModel,
                makeEditModel: container.makeEditRecordViewModel
            )
            .tabItem { Label("RECORDS", systemImage: "doc.text.fill") }

            WorkplaceListView(
                model: container.makeWorkplaceListViewModel(),
                makeEditModel: container.makeWorkplaceEditViewModel,
                makeCreateModel: container.makeWorkplaceCreateViewModel
            )
            .tabItem { Label("WORKPLACE", systemImage: "building.2.fill") }
        }
        .tint(AppColor.primary)
    }
}
