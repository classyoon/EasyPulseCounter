//
//  ContentView.swift
//  EasyPulseCounter
//
//  Created by Conner Yoon on 8/15/25.
//

import SwiftUI

// MARK: - Main App
struct ContentView: View {
    @StateObject private var measurementState = MeasurementState()
    @StateObject private var historyManager = HistoryManager()
    
    var body: some View {
        TabView {
            MeasurementView()
                .tabItem {
                    Image(systemName: "chart.line.uptrend.xyaxis")
                    Text("Measure")
                }
                .environmentObject(measurementState)
                .environmentObject(historyManager)
            
            ReferenceChartsView()
                .tabItem {
                    Image(systemName: "chart.bar.doc.horizontal")
                    Text("Reference Charts")
                }
            
            HistoryView()
                .tabItem {
                    Image(systemName: "clock.arrow.circlepath")
                    Text("History")
                }
                .environmentObject(historyManager)
        }
        .accentColor(.blue)
    }
}
#Preview {
    ContentView()
}
