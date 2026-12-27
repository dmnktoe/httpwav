#if os(iOS)
import UIKit

enum AppIcon: String, CaseIterable, Identifiable {
    case wave = "cd"
    case threes = "Threes"

    static let standard = AppIcon.wave

    static var current: AppIcon { AppIcon(alternateName: UIApplication.shared.alternateIconName) }

    var id: Self { self }

    var alternateName: String? { self == .standard ? nil : rawValue }

    init(alternateName: String?) {
        self = alternateName.flatMap(AppIcon.init(rawValue:)) ?? .standard
    }

    var title: String {
        switch self {
        case .wave: "httpwav"
        case .threes: "33"
        }
    }
}
#endif
