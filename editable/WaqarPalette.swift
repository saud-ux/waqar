// WaqarPalette.swift — design token source sample to copy into the iOS target.
// SwiftUI  ·  Core palette only; choose semantic colors/asset catalog variants for dark mode.
import SwiftUI

enum WaqarPalette {
    static let forest = Color(red: 41/255, green: 73/255, blue: 54/255)
    static let forestDeep = Color(red: 35/255, green: 79/255, blue: 64/255)
    static let sage = Color(red: 121/255, green: 148/255, blue: 129/255)
    static let sageSoft = Color(red: 228/255, green: 237/255, blue: 229/255)
    static let ivory = Color(red: 248/255, green: 246/255, blue: 239/255)
    static let cream = Color(red: 255/255, green: 253/255, blue: 248/255)
    static let sand = Color(red: 217/255, green: 201/255, blue: 170/255)
    static let ink = Color(red: 36/255, green: 63/255, blue: 49/255)
}

// Example only: respect SwiftUI localization and accessibility, not hardcoded status bars.
struct WaqarCard<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        content
            .padding(16)
            .background(WaqarPalette.cream, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(WaqarPalette.sageSoft))
    }
}
