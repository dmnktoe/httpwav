#if !os(watchOS)
import SwiftUI

enum OnboardingPage: Int, CaseIterable {
    case welcome, library, playback, devices, signIn

    static let introduction = allCases.filter { $0 != .signIn }

    var next: OnboardingPage? { OnboardingPage(rawValue: rawValue + 1) }
    var previous: OnboardingPage? { OnboardingPage(rawValue: rawValue - 1) }

    var formation: WaveFormation {
        switch self {
        case .welcome: .wave
        case .library: .covers
        case .playback: .gapless
        case .devices: .devices
        case .signIn: .ring
        }
    }

    var title: LocalizedStringKey {
        switch self {
        case .welcome: "Welcome to\n**httpwav**"
        case .library: "Always at Hand"
        case .playback: "Gapless Playback"
        case .devices: "One Library, Every Device"
        case .signIn: "Sign In"
        }
    }

    var detail: LocalizedStringKey {
        switch self {
        case .welcome: "Your music, from your own server."
        case .library: "Browse, sort and search without waiting, even when the server is out of reach."
        case .playback: "Albums play without a break, with crossfade and ReplayGain if you like."
        case .devices: "On your Mac, iPhone, iPad and Apple Watch. And your iPhone controls the Mac in the same network."
        case .signIn: "Sign in to your Navidrome server."
        }
    }
}
#endif
