//
//  TrainWidgetsBundle.swift
//  TrainWidgets
//
//  The widget extension's entry point. Every Train widget is listed here;
//  one extension holds them all.
//

import SwiftUI
import WidgetKit

/// The extension's entry point.
@main
struct TrainWidgetsBundle: WidgetBundle {
    var body: some Widget {
        TodayWidget()
        CoachVoiceWidget()
    }
}
