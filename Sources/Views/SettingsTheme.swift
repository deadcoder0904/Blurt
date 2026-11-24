import AppKit
import SwiftUI

enum Palette {
    static let brand = dynamic(light: (0.000, 0.478, 1.000), dark: (0.039, 0.518, 1.000))
    static let accent = brand
    static let onBrand = Color.white

    static let prominentButtonFill = brand
    static let prominentButtonForeground = Color.white
    static let ink = dynamic(light: (0.110, 0.110, 0.118), dark: (0.949, 0.949, 0.969))
    static let secondaryInk = dynamic(light: (0.431, 0.431, 0.451), dark: (0.557, 0.557, 0.576))

    static let focus = dynamic(light: (0.204, 0.780, 0.349), dark: (0.188, 0.820, 0.345))
    static let distraction = dynamic(light: (1.000, 0.231, 0.188), dark: (1.000, 0.271, 0.227))
    static let reward = dynamic(light: (1.000, 0.584, 0.000), dark: (1.000, 0.624, 0.039))

    static let contentFill = dynamic(light: (0.925, 0.925, 0.941), dark: (0.039, 0.039, 0.047))
    static let cardFill = dynamic(light: (0.965, 0.965, 0.976), dark: (0.102, 0.102, 0.118))
    static let inputFill = dynamic(light: (1.000, 1.000, 1.000), dark: (0.067, 0.067, 0.078))
    static let insetFill = dynamic(light: (0.000, 0.000, 0.000), dark: (1.000, 1.000, 1.000), lightAlpha: 0.05, darkAlpha: 0.07)
    static let iconBadgeFill = dynamic(light: (0.000, 0.000, 0.000), dark: (1.000, 1.000, 1.000), lightAlpha: 0.05, darkAlpha: 0.07)
    static let track = dynamic(light: (0.000, 0.000, 0.000), dark: (0.067, 0.067, 0.078), lightAlpha: 0.06, darkAlpha: 1)
    static let thumbFill = brand
    static let stroke = dynamic(light: (0.000, 0.000, 0.000), dark: (1.000, 1.000, 1.000), lightAlpha: 0.10, darkAlpha: 0.10)
    static let strokeStrong = dynamic(light: (0.000, 0.000, 0.000), dark: (1.000, 1.000, 1.000), lightAlpha: 0.14, darkAlpha: 0.14)

    static let windowBackgroundNSColor = dynamicNSColor(
        light: (0.965, 0.965, 0.976),
        dark: (0.102, 0.102, 0.118)
    )
    static let contentNSColor = dynamicNSColor(
        light: (0.925, 0.925, 0.941),
        dark: (0.039, 0.039, 0.047)
    )

    private static func dynamic(
        light: (CGFloat, CGFloat, CGFloat),
        dark: (CGFloat, CGFloat, CGFloat),
        lightAlpha: CGFloat = 1,
        darkAlpha: CGFloat = 1
    ) -> Color {
        Color(nsColor: dynamicNSColor(light: light, dark: dark, lightAlpha: lightAlpha, darkAlpha: darkAlpha))
    }

    private static func dynamicNSColor(
        light: (CGFloat, CGFloat, CGFloat),
        dark: (CGFloat, CGFloat, CGFloat),
        lightAlpha: CGFloat = 1,
        darkAlpha: CGFloat = 1
    ) -> NSColor {
        NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .vibrantDark, .accessibilityHighContrastDarkAqua]) != nil
            let c = isDark ? dark : light
            return NSColor(srgbRed: c.0, green: c.1, blue: c.2, alpha: isDark ? darkAlpha : lightAlpha)
        }
    }
}

struct TonePill: View {
    let text: String
    var systemImage: String?
    var tone: Color = Palette.brand
    var font: Font = .caption.weight(.semibold)

    var body: some View {
        let isNeutral = (tone == Palette.ink || tone == .secondary)
        HStack(spacing: 4.5) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: 10, weight: .semibold))
                    .symbolRenderingMode(.monochrome)
                    .foregroundStyle(isNeutral ? Palette.ink.opacity(0.85) : tone)
            }
            Text(text)
                .lineLimit(1)
        }
        .font(font)
        .foregroundStyle(isNeutral ? Color.primary.opacity(0.9) : tone)
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(
            Capsule().fill(isNeutral ? Palette.iconBadgeFill : tone.opacity(0.12))
        )
        .overlay(
            Capsule()
                .strokeBorder(isNeutral ? Palette.strokeStrong.opacity(0.75) : tone.opacity(0.26), lineWidth: 0.85)
        )
    }
}

struct IconTile: View {
    let systemImage: String
    var tone: Color = Palette.ink
    var size: CGFloat = 32
    var prominent: Bool = false

    var body: some View {
        let isMuted = (tone == .secondary)
        let isNeutral = (tone == Palette.ink)
        Image(systemName: systemImage)
            .font(.system(size: size * 0.44, weight: .semibold))
            .symbolRenderingMode(.monochrome)
            .foregroundStyle(
                isMuted
                    ? Color.secondary
                    : (prominent ? Palette.onBrand : (isNeutral ? Palette.ink : tone))
            )
            .frame(width: size, height: size)
            .background(
                RoundedRectangle(cornerRadius: size * 0.25, style: .continuous)
                    .fill(
                        isMuted
                            ? Palette.insetFill
                            : (prominent
                                ? (isNeutral ? Palette.accent : tone)
                                : (isNeutral ? Palette.iconBadgeFill : tone.opacity(0.13)))
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: size * 0.25, style: .continuous)
                    .strokeBorder(
                        prominent && !isMuted
                            ? Color.clear
                            : (isNeutral || isMuted ? Palette.stroke : tone.opacity(0.24)),
                        lineWidth: 0.85
                    )
            )
    }
}

struct DGButtonLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 5) {
            configuration.icon
                .font(.system(size: 11, weight: .semibold))
            configuration.title
        }
    }
}

struct DGProminentButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .labelStyle(DGButtonLabelStyle())
            .font(.system(size: 12, weight: .semibold))
            .textCase(nil)
            .foregroundStyle(Palette.prominentButtonForeground)
            .tint(Palette.prominentButtonForeground)
            .padding(.horizontal, 12)
            .frame(minHeight: 28)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(Palette.prominentButtonFill)
                    .shadow(color: .black.opacity(0.12), radius: 1.5, y: 0.5)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.5)
            )
            .opacity(!isEnabled ? 0.38 : (configuration.isPressed ? 0.82 : 1.0))
            .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
    }
}

struct DGSecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .labelStyle(DGButtonLabelStyle())
            .font(.system(size: 12, weight: .medium))
            .textCase(nil)
            .foregroundStyle(Color.primary)
            .tint(Color.primary)
            .padding(.horizontal, 12)
            .frame(minHeight: 28)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(Palette.insetFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(Palette.strokeStrong, lineWidth: 0.75)
            )
            .opacity(!isEnabled ? 0.38 : (configuration.isPressed ? 0.78 : 1.0))
            .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
    }
}

extension View {
    func dgTextFieldBox(height: CGFloat = 28, cornerRadius: CGFloat = 7) -> some View {
        self
            .textFieldStyle(.plain)
            .font(.system(size: 12.5))
            .padding(.horizontal, 10)
            .frame(height: height)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(Palette.inputFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(Palette.strokeStrong, lineWidth: 0.75)
            )
    }
}

struct DGSegmentedControl<Item: Hashable & Identifiable>: View {
    let items: [Item]
    @Binding var selection: Item
    let title: (Item) -> String
    var expandToFill: Bool = true

    var body: some View {
        HStack(spacing: 2) {
            ForEach(items) { item in
                let isSelected = (selection == item)
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        selection = item
                    }
                } label: {
                    Text(title(item))
                        .font(.system(size: 12, weight: isSelected ? .semibold : .medium))
                        .textCase(nil)
                        .foregroundStyle(isSelected ? Color.white : Palette.secondaryInk)
                        .lineLimit(1)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 24)
                        .frame(maxWidth: expandToFill ? .infinity : nil)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(isSelected ? Palette.thumbFill : Color.clear)
                                .shadow(color: isSelected ? .black.opacity(0.16) : .clear, radius: 1.5, y: 1)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2.5)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Palette.track)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(Palette.stroke, lineWidth: 0.75)
        )
        .fixedSize(horizontal: !expandToFill, vertical: true)
    }
}
