import AppKit
import SwiftUI

struct ColorView: View {
    @ObservedObject var store = Store.shared

    var body: some View {
        VStack(alignment: .leading) {
            HStack {
                Button("Pick a colour from screen") { pick() }
                Spacer()
                Button("Copy favourites as palette") {
                    Clipboard.copy(store.data.colors.filter(\.favorite).map(hex).joined(separator: ", "))
                }.disabled(!store.data.colors.contains { $0.favorite })
                Button("Clear history") { store.data.colors.removeAll { !$0.favorite } }
            }
            ScrollView {
                ForEach(store.data.colors.reversed()) { c in
                    let hsl = Logic.hsl(r: c.r, g: c.g, b: c.b)
                    let rgb = "rgb(\(Int((c.r * 255).rounded())), \(Int((c.g * 255).rounded())), \(Int((c.b * 255).rounded())))"
                    let hslText = "hsl(\(hsl.h), \(hsl.s)%, \(hsl.l)%)"
                    HStack {
                        RoundedRectangle(cornerRadius: 6).fill(Color(.sRGB, red: c.r, green: c.g, blue: c.b)).frame(width: 30, height: 22)
                        Button(hex(c)) { Clipboard.copy(hex(c)) }
                        Button(rgb) { Clipboard.copy(rgb) }
                        Button(hslText) { Clipboard.copy(hslText) }
                        Spacer()
                        IconButton(symbol: c.favorite ? "star.fill" : "star", label: "Favourite") {
                            if let i = store.data.colors.firstIndex(where: { $0.id == c.id }) { store.data.colors[i].favorite.toggle() }
                        }
                    }.controlSize(.small)
                }
            }
        }
    }

    private func hex(_ c: ColorEntry) -> String {
        String(format: "#%02X%02X%02X", Int((c.r * 255).rounded()), Int((c.g * 255).rounded()), Int((c.b * 255).rounded()))
    }

    private func pick() {
        IslandState.shared.holdOpen = true
        NSColorSampler().show { color in
            IslandState.shared.holdOpen = false
            guard let c = color?.usingColorSpace(.sRGB) else { return }
            store.data.colors.append(ColorEntry(r: c.redComponent, g: c.greenComponent, b: c.blueComponent))
            if store.data.colors.count > 60, let i = store.data.colors.firstIndex(where: { !$0.favorite }) { store.data.colors.remove(at: i) }
        }
    }
}
