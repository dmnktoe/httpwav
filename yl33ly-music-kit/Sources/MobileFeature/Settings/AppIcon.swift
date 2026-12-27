#if os(iOS)
import UIKit

enum AppIcon: String, CaseIterable, Identifiable {
    case wave = "cd"
    case threes = "Threes"
    case glassDisc = "GlassDisc"
    case drive = "Drive"
    case pinkPlay = "PinkPlay"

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
        case .glassDisc: String(localized: "Glass Disc")
        case .drive: String(localized: "Record Drive")
        case .pinkPlay: String(localized: "Pink Play")
        }
    }
}
#endif
