import SwiftUI
import UIKit

/// App colour. Default "Ink" = black and white.
enum AccentStyle: String, CaseIterable, Identifiable {
    case ink, tennis

    static let storageKey = "accentStyle"
    var id: String { rawValue }

    var title: String {
        switch self {
        case .ink: return "Ink (black & white)"
        case .tennis: return "Tennis green"
        }
    }

    var color: Color {
        switch self {
        case .ink: return Color(white: 0.94)
        case .tennis: return Color(red: 0.80, green: 0.96, blue: 0.32)
        }
    }

    static var current: AccentStyle {
        AccentStyle(rawValue: UserDefaults.standard.string(forKey: storageKey) ?? "") ?? .ink
    }
}

/// The app icons you can choose in Settings (they live in Assets.xcassets).
enum AppIconChoice: String, CaseIterable, Identifiable {
    case ink, paper, kanji

    var id: String { rawValue }

    var title: String {
        switch self {
        case .ink: return "Ensō"
        case .paper: return "Ensō + 忍"
        case .kanji: return "忍"
        }
    }

    /// nil = the main icon
    var iconName: String? {
        switch self {
        case .ink: return nil
        case .paper: return "AppIcon-Paper"
        case .kanji: return "AppIcon-Kanji"
        }
    }

    var preview: String { "iconpreview_\(rawValue).png" }
}

enum Theme {
    static var accent: Color { AccentStyle.current.color }
    static let card = Color.white.opacity(0.06)
    static let cardStrong = Color.white.opacity(0.11)
    static let danger = Color(red: 1.0, green: 0.42, blue: 0.38)
    static let warning = Color(red: 1.0, green: 0.76, blue: 0.30)
}

struct Card<Content: View>: View {
    private let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }

    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

struct SectionLabel: View {
    let text: String
    var body: some View {
        Text(text.uppercased())
            .font(.caption.weight(.semibold))
            .tracking(1)
            .foregroundStyle(.secondary)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.black)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(Theme.accent, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(Theme.cardStrong, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

struct Chip: View {
    let text: String
    var selected = false
    var body: some View {
        Text(text)
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .foregroundStyle(selected ? Color.black : Color.white)
            .background(selected ? Theme.accent : Theme.cardStrong, in: Capsule())
    }
}

// MARK: - Images bundled with the app

enum BundleImages {
    private static let cache = NSCache<NSString, UIImage>()

    static func load(_ fileName: String) -> UIImage? {
        if let cached = cache.object(forKey: fileName as NSString) { return cached }
        let base = (fileName as NSString).deletingPathExtension
        let ext = (fileName as NSString).pathExtension
        guard let url = Bundle.main.url(forResource: base, withExtension: ext.isEmpty ? "jpg" : ext),
              let image = UIImage(contentsOfFile: url.path) else { return nil }
        cache.setObject(image, forKey: fileName as NSString)
        return image
    }

    /// Makes a photo smaller before saving it.
    static func compressed(_ data: Data, maxSide: CGFloat = 1200) -> Data? {
        guard let image = UIImage(data: data) else { return nil }
        let scale = min(1, maxSide / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: size)
        let resized = renderer.image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
        return resized.jpegData(compressionQuality: 0.75)
    }
}

struct ExerciseThumb: View {
    let exercise: Exercise
    var size: CGFloat = 48

    var body: some View {
        Group {
            if let name = exercise.images.first, let image = BundleImages.load(name) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .background(Color.white)
            } else {
                Theme.cardStrong
                    .overlay(
                        Image(systemName: exercise.category.icon)
                            .foregroundStyle(.secondary)
                    )
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

struct ExerciseRow: View {
    let exercise: Exercise
    var showChevron = false

    var body: some View {
        HStack(spacing: 12) {
            ExerciseThumb(exercise: exercise)
            VStack(alignment: .leading, spacing: 2) {
                Text(exercise.name)
                    .font(.body.weight(.medium))
                    .foregroundStyle(.white)
                Text(exercise.targetText)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if showChevron {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .contentShape(Rectangle())
    }
}

/// Small −  value  + control. Big tap targets, no keyboard.
struct NumberStepper: View {
    @Binding var value: Int
    var step = 1
    var unit = ""

    var body: some View {
        HStack(spacing: 4) {
            Button { value = max(0, value - step) } label: {
                Image(systemName: "minus")
                    .frame(width: 30, height: 30)
                    .background(Theme.cardStrong, in: Circle())
            }
            .buttonStyle(.plain)

            Text("\(value)\(unit)")
                .font(.body.monospacedDigit().weight(.semibold))
                .frame(minWidth: 36)

            Button { value += step } label: {
                Image(systemName: "plus")
                    .frame(width: 30, height: 30)
                    .background(Theme.cardStrong, in: Circle())
            }
            .buttonStyle(.plain)
        }
    }
}
