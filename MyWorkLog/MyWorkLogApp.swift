//
//  MyWorkLogApp.swift
//  MyWorkLog
//
//  Created by Sooik Kim on 6/22/26.
//

import SwiftUI
import WorkLogKit

@main
struct MyWorkLogApp: App {
    @State private var container = AppContainer()

    var body: some Scene {
        WindowGroup {
            RootView(container: container)
                .preferredColorScheme(.dark)
        }
    }
}
