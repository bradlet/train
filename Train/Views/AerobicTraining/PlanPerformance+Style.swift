//
//  PlanPerformance+Style.swift
//  Train
//
//  How a classified workout looks: green when done, dulled and hatched
//  green when partway (`CompletionStyle`). The classification itself lives
//  in TrainCore's PlanPerformance.
//

import SwiftUI

extension PlanPerformance {

    /// Done or partway. Above plan is simply done: extra work isn't
    /// rewarded, so nothing nudges the athlete to overdo it.
    var completion: CompletionStyle {
        self == .belowPlan ? .partial : .complete
    }

    /// Tint for the completed (left) half of the split card. Never a warning
    /// colour: done is green, partway is a dulled green.
    var color: Color { completion.color }
}
