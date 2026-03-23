//
//  SmallBizHubApp.swift
//  SmallBizHub
//

import SwiftUI

@main
struct SmallBizHubApp: App {
    @State private var store = DataStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
        }
    }
}
