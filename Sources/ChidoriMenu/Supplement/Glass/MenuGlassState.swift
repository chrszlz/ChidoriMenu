//
//  MenuGlassState.swift
//  ChidoriMenu
//
//  Created by Chris Zelazo on 11/3/26.
//

#if !targetEnvironment(macCatalyst)
import Observation
import UIKit

@MainActor
@Observable
final class MenuGlassState {
    var isExpanded = true
    var size = CGSize.zero
    var anchor = CGPoint.zero
}
#endif
