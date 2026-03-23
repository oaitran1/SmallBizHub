//
//  PlatformColors.swift
//  SmallBizHub
//
//  Cross-platform compatibility so the app compiles on macOS too.
//

import SwiftUI

#if os(macOS)
import AppKit

// MARK: - NSColor extensions for iOS-equivalent system colors
extension NSColor {
    static var systemBackground: NSColor { .windowBackgroundColor }
    static var systemGroupedBackground: NSColor { .controlBackgroundColor }
    static var systemGray6: NSColor { .controlBackgroundColor }
    static var systemGray5: NSColor { .separatorColor }
    static var systemGray4: NSColor { .tertiaryLabelColor }
    static var systemGray3: NSColor { .quaternaryLabelColor }
    static var label: NSColor { .labelColor }
    static var secondaryLabel: NSColor { .secondaryLabelColor }
}

// MARK: - iOS-only SwiftUI modifier shims (no-ops on macOS)

enum UIKeyboardType: Int {
    case `default` = 0, asciiCapable, numbersAndPunctuation, URL, numberPad,
         phonePad, namePhonePad, emailAddress, decimalPad, twitter, webSearch,
         asciiCapableNumberPad
}

extension View {
    func keyboardType(_ type: UIKeyboardType) -> some View { self }
}

enum MacTextInputAutocapitalization {
    case never, words, sentences, characters
}

extension View {
    func textInputAutocapitalization(_ autocapitalization: MacTextInputAutocapitalization?) -> some View { self }
}

// fullScreenCover shim — falls back to .sheet on macOS
extension View {
    func fullScreenCover<Item: Identifiable, Content: View>(
        item: Binding<Item?>,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping (Item) -> Content
    ) -> some View {
        self.sheet(item: item, onDismiss: onDismiss, content: content)
    }
}

// navigationBarTitleDisplayMode shim
enum MacNavigationBarTitleDisplayMode { case automatic, inline, large }

extension View {
    func navigationBarTitleDisplayMode(_ displayMode: MacNavigationBarTitleDisplayMode) -> some View { self }
}

// EditButton shim — no-op on macOS
struct EditButton: View {
    var body: some View {
        EmptyView()
    }
}
#endif
