import SwiftUI
import UIKit

// MARK: - Theme colors (warm workshop palette)

enum BeadColors {
    static let background = Color(uiColor: UIColor { t in
        t.userInterfaceStyle == .dark
            ? UIColor(red: 0.078, green: 0.071, blue: 0.063, alpha: 1)
            : UIColor(red: 0.984, green: 0.969, blue: 0.945, alpha: 1)
    })
    static let surface = Color(uiColor: UIColor { t in
        t.userInterfaceStyle == .dark
            ? UIColor(red: 0.118, green: 0.106, blue: 0.094, alpha: 1)
            : UIColor.white
    })
    static let surfaceElevated = Color(uiColor: UIColor { t in
        t.userInterfaceStyle == .dark
            ? UIColor(red: 0.157, green: 0.141, blue: 0.125, alpha: 1)
            : UIColor(red: 1, green: 0.996, blue: 0.988, alpha: 1)
    })
    static let border = Color(uiColor: UIColor { t in
        t.userInterfaceStyle == .dark
            ? UIColor(red: 0.290, green: 0.255, blue: 0.220, alpha: 1)
            : UIColor(red: 0.898, green: 0.867, blue: 0.824, alpha: 1)
    })
    static let textPrimary = Color(uiColor: UIColor { t in
        t.userInterfaceStyle == .dark
            ? UIColor(red: 0.961, green: 0.945, blue: 0.922, alpha: 1)
            : UIColor(red: 0.133, green: 0.106, blue: 0.090, alpha: 1)
    })
    static let textSecondary = Color(uiColor: UIColor { t in
        t.userInterfaceStyle == .dark
            ? UIColor(red: 0.690, green: 0.647, blue: 0.600, alpha: 1)
            : UIColor(red: 0.420, green: 0.369, blue: 0.322, alpha: 1)
    })
    static let chipIdle = Color(uiColor: UIColor { t in
        t.userInterfaceStyle == .dark
            ? UIColor(red: 0.200, green: 0.180, blue: 0.157, alpha: 1)
            : UIColor(red: 0.945, green: 0.925, blue: 0.894, alpha: 1)
    })
    static let cropWorkbench = Color(uiColor: UIColor { t in
        t.userInterfaceStyle == .dark
            ? UIColor(red: 0.047, green: 0.043, blue: 0.039, alpha: 1)
            : UIColor(red: 0.110, green: 0.098, blue: 0.086, alpha: 1)
    })
    static let glowWarm = Color(red: 0.96, green: 0.72, blue: 0.55).opacity(0.35)

    static let checkerLight = Color(uiColor: UIColor { t in
        t.userInterfaceStyle == .dark
            ? UIColor(white: 0.28, alpha: 1)
            : UIColor(white: 0.92, alpha: 1)
    })
    static let checkerDark = Color(uiColor: UIColor { t in
        t.userInterfaceStyle == .dark
            ? UIColor(white: 0.22, alpha: 1)
            : UIColor(white: 0.78, alpha: 1)
    })
}

// MARK: - Transparency checkerboard

struct BeadTransparencyCheckerboard: View {
    var cell: CGFloat = 10

    var body: some View {
        Canvas { context, size in
            let cols = max(1, Int(ceil(size.width / cell)))
            let rows = max(1, Int(ceil(size.height / cell)))
            for row in 0..<rows {
                for col in 0..<cols {
                    let rect = CGRect(
                        x: CGFloat(col) * cell,
                        y: CGFloat(row) * cell,
                        width: cell,
                        height: cell
                    )
                    let light = (row + col).isMultiple(of: 2)
                    context.fill(
                        Path(rect),
                        with: .color(light ? BeadColors.checkerLight : BeadColors.checkerDark)
                    )
                }
            }
        }
    }
}

struct BeadTransparentImage: View {
    let image: UIImage

    var body: some View {
        ZStack {
            BeadTransparencyCheckerboard(cell: 8)
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
        }
    }
}

enum BeadHaptics {
    static func light() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
    static func medium() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }
    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}

// MARK: - Layout modifiers

struct BeadScreenBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(BeadColors.background.ignoresSafeArea())
    }
}

struct BeadCard: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(16)
            .background(BeadColors.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(BeadColors.border, lineWidth: 1)
            }
    }
}

extension View {
    func beadScreenBackground() -> some View { modifier(BeadScreenBackground()) }
    func beadCard() -> some View { modifier(BeadCard()) }

    /// Keeps forms and hero content readable on iPad, iPhone Duo inner display, and Split View.
    func beadReadableContentWidth(maxWidth: CGFloat = 560) -> some View {
        modifier(BeadReadableContentWidth(maxWidth: maxWidth))
    }
}

struct BeadReadableContentWidth: ViewModifier {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    var maxWidth: CGFloat

    func body(content: Content) -> some View {
        Group {
            if horizontalSizeClass == .regular {
                content
                    .frame(maxWidth: maxWidth)
                    .frame(maxWidth: .infinity)
            } else {
                content
            }
        }
    }
}

// MARK: - Brand hero

struct BrandIconBadge: View {
    var size: CGFloat = 108

    var body: some View {
        Image("BrandIcon")
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)
                    .strokeBorder(BeadColors.border.opacity(0.65), lineWidth: 1.5)
            }
            .shadow(color: BeadColors.glowWarm, radius: 18, y: 10)
            .shadow(color: Color.black.opacity(0.08), radius: 12, y: 6)
    }
}

// MARK: - Buttons

struct BeadPrimaryButtonStyle: ButtonStyle {
    var isEnabled: Bool = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(Color.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(
                Color.accentColor.opacity(isEnabled ? (configuration.isPressed ? 0.82 : 1) : 0.45),
                in: Capsule(style: .continuous)
            )
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.spring(response: 0.28, dampingFraction: 0.72), value: configuration.isPressed)
    }
}

struct BeadChipStyle: ButtonStyle {
    let isSelected: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .monospacedDigit()
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .foregroundStyle(isSelected ? Color.white : BeadColors.textSecondary)
            .background(
                isSelected ? Color.accentColor : BeadColors.chipIdle,
                in: Capsule(style: .continuous)
            )
            .overlay {
                if !isSelected {
                    Capsule(style: .continuous)
                        .strokeBorder(BeadColors.border, lineWidth: 1)
                }
            }
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.8), value: configuration.isPressed)
    }
}

struct BeadToolButton: View {
    let title: String
    let systemImage: String
    let action: () -> Void

    var body: some View {
        Button(action: {
            BeadHaptics.light()
            action()
        }) {
            VStack(spacing: 6) {
                Image(systemName: systemImage)
                    .font(.body.weight(.medium))
                Text(title)
                    .font(.caption2.weight(.medium))
            }
            .foregroundStyle(BeadColors.textPrimary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(BeadColors.surfaceElevated, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(BeadColors.border, lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Color utilities

extension Color {
    init(beadHex hex: String) {
        var s = hex.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if s.hasPrefix("#") { s.removeFirst() }
        if s.count == 3 {
            s = s.map { String([$0, $0]) }.joined()
        }
        var rgb: UInt64 = 0
        Scanner(string: s).scanHexInt64(&rgb)
        self.init(
            red: Double((rgb >> 16) & 0xFF) / 255,
            green: Double((rgb >> 8) & 0xFF) / 255,
            blue: Double(rgb & 0xFF) / 255
        )
    }
}

/// Labeled numeric row with a hidden-label `Stepper` (+/−), matching border-ring controls on the result screen.
struct BeadNumericStepperRow: View {
    let title: String
    var helper: String? = nil
    @Binding var value: Int
    let range: ClosedRange<Int>
    var onCommit: ((Int) -> Void)? = nil

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(BeadColors.textPrimary)
                if let helper, !helper.isEmpty {
                    Text(helper)
                        .font(.caption)
                        .foregroundStyle(BeadColors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            Text("\(value)")
                .font(.title3.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(BeadColors.textPrimary)
                .frame(minWidth: 28, alignment: .trailing)
            Stepper(
                value: Binding(
                    get: { value },
                    set: { newVal in
                        let clamped = min(range.upperBound, max(range.lowerBound, newVal))
                        value = clamped
                        onCommit?(clamped)
                    }
                ),
                in: range
            ) {
                EmptyView()
            }
            .labelsHidden()
        }
        .padding(12)
        .background(BeadColors.chipIdle, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(BeadColors.border, lineWidth: 1)
        }
    }
}

struct BeadColorDot: View {
    let hex: String
    var diameter: CGFloat = 20
    var showsRing: Bool = true

    var body: some View {
        Circle()
            .fill(Color(beadHex: hex))
            .frame(width: diameter, height: diameter)
            .overlay {
                if showsRing {
                    Circle().strokeBorder(BeadColors.border, lineWidth: 1)
                }
            }
    }
}

func beadFormattedCount(_ value: Int, languageMode: AppLanguageMode) -> String {
    value.formatted(.number.locale(L10n.locale(for: languageMode)))
}

func beadPaletteSwatch(hexList: [String], limit: Int = 6) -> some View {
    HStack(spacing: -4) {
        ForEach(Array(hexList.prefix(limit).enumerated()), id: \.offset) { _, hex in
            BeadColorDot(hex: hex, diameter: 18, showsRing: true)
        }
    }
}