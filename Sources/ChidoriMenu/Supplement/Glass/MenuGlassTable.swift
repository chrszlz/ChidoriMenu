//
//  MenuGlassTable.swift
//  ChidoriMenu
//
//  Created by Chris Zelazo on 11/3/26.
//

#if !targetEnvironment(macCatalyst)
import SwiftUI

struct MenuGlassTable: UIViewRepresentable {
    let container: MenuGlassTableContainer

    func makeUIView(context: Context) -> MenuGlassTableContainer {
        container
    }

    func updateUIView(_ uiView: MenuGlassTableContainer, context: Context) {}
}
#endif
