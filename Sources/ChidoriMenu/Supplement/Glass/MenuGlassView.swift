//
//  MenuGlassView.swift
//  ChidoriMenu
//
//  Created by Chris Zelazo on 11/3/26.
//

#if !targetEnvironment(macCatalyst)
import SwiftUI

@available(iOS 26.0, *)
struct MenuGlassView: View {
    let state: MenuGlassState
    let tableContainer: MenuGlassTableContainer
    let glass: Glass

    @Namespace private var namespace

    var body: some View {
        let scaleX: CGFloat = state.isExpanded ? 1 : 0.58
        let scaleY: CGFloat = state.isExpanded ? 1 : 0.50
        let cornerRadius = MenuLayout.cornerRadius * (state.isExpanded ? 1 : 1.35)
        // Keep the presentation anchor fixed as the surface scales, including
        // anchors outside the menu when placement is constrained by screen edges.
        let offsetX = (state.anchor.x - state.size.width / 2) * (1 - scaleX)
        let offsetY = (state.anchor.y - state.size.height / 2) * (1 - scaleY)

        GlassEffectContainer {
            // Scale the live rows with the surface instead of revealing them
            // through an expanding clip.
            ZStack {
                if state.isExpanded {
                    MenuGlassTable(container: tableContainer)
                        .frame(width: state.size.width, height: state.size.height)
                        .transition(.opacity)
                }
            }
                .frame(width: state.size.width, height: state.size.height)
                .scaleEffect(x: scaleX, y: scaleY)
                .frame(width: state.size.width * scaleX, height: state.size.height * scaleY)
                .clipShape(.rect(cornerRadius: cornerRadius))
                .glassEffect(state.isExpanded ? glass : .identity, in: .rect(cornerRadius: cornerRadius))
                .glassEffectID("menu", in: namespace)
                .glassEffectTransition(.matchedGeometry)
                .opacity(state.isExpanded ? 1 : 0)
                .offset(x: offsetX, y: offsetY)
                .frame(width: state.size.width, height: state.size.height)
        }
    }
}
#endif
