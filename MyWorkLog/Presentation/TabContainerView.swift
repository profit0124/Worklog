//
//  TabContainerView.swift
//  MyWorkLog
//
//  메인 탭 컨테이너 (Home / Records / Workplace).
//

import SwiftUI

struct TabContainerView: View {
    let container: AppContainer

    var body: some View {
        TabView {
            HomeView(container: container)
                .tabItem { Label("HOME", systemImage: "bolt.fill") }

            RecordsView(container: container)
                .tabItem { Label("RECORDS", systemImage: "doc.text.fill") }

            WorkplaceListView(container: container)
                .tabItem { Label("WORKPLACE", systemImage: "building.2.fill") }
        }
        .tint(AppColor.primary)
    }
}
