import SwiftUI

// MARK: - Liquid Glass compatibility
//
// The app's visual language uses iOS 26 Liquid Glass. To keep the minimum
// deployment target below 26 (so older devices can install), every Glass API
// is funnelled through the wrappers here, which fall back to a material
// treatment on older systems. iOS 26+ users get the real thing unchanged.

extension View {

    /// `glassEffect(in:)` on iOS 26+, `.ultraThinMaterial` below.
    @ViewBuilder
    func compatGlass<S: Shape>(in shape: S) -> some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            self.glassEffect(in: shape)
        } else {
            self.background(.ultraThinMaterial, in: shape)
        }
    }

    /// `glassEffect(.regular, in:)` on iOS 26+, `.ultraThinMaterial` below.
    @ViewBuilder
    func compatGlassRegular<S: Shape>(in shape: S) -> some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            self.glassEffect(.regular, in: shape)
        } else {
            self.background(.ultraThinMaterial, in: shape)
        }
    }

    /// `.buttonStyle(.glass)` on iOS 26+, `.bordered` below.
    @ViewBuilder
    func compatGlassButton() -> some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            self.buttonStyle(.glass)
        } else {
            self.buttonStyle(.bordered)
        }
    }

    /// `.buttonStyle(.glassProminent)` on iOS 26+, `.borderedProminent` below.
    @ViewBuilder
    func compatGlassProminentButton() -> some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            self.buttonStyle(.glassProminent)
        } else {
            self.buttonStyle(.borderedProminent)
        }
    }
}

// MARK: - Container

/// `GlassEffectContainer` on iOS 26+; a plain passthrough below, where the
/// container has no equivalent (it only coordinates blending between
/// sibling glass elements, so dropping it is visually safe).
struct CompatGlassContainer<Content: View>: View {

    private let spacing: CGFloat
    private let content: () -> Content

    init(spacing: CGFloat, @ViewBuilder content: @escaping () -> Content) {
        self.spacing = spacing
        self.content = content
    }

    var body: some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) { content() }
        } else {
            content()
        }
    }
}
