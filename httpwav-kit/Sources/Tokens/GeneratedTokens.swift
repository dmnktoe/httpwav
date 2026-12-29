import SwiftUI

extension Palette {
    public static let rankGold = Color(red: 0.949, green: 0.702, blue: 0.161)
    public static let rankSilver = Color(red: 0.600, green: 0.651, blue: 0.729)
    public static let rankBronze = Color(red: 0.780, green: 0.471, blue: 0.271)
}

public enum Spacing {
    public static let xxs: CGFloat = 2
    public static let xs: CGFloat = 4
    public static let s: CGFloat = 8
    public static let m: CGFloat = 12
    public static let l: CGFloat = 16
    public static let xl: CGFloat = 24
    public static let xxl: CGFloat = 32
}

public enum Radius {
    public static let thumbnail: CGFloat = 6
    public static let tile: CGFloat = 10
    public static let artwork: CGFloat = 16
    public static let card: CGFloat = 32
}

public enum CoverMetric {
    public static let accessory: CGFloat = 30
    public static let row: CGFloat = 44
    public static let listItem: CGFloat = 52
    public static let tileMinimum: CGFloat = 150
    public static let tileMaximum: CGFloat = 220
    public static let shelf: CGFloat = 140
    public static let portrait: CGFloat = 180
    public static let header: CGFloat = 240
    public static let heroMaximum: CGFloat = 340
}

public enum TextSize {
    public static let figure: CGFloat = 34
    public static let headline: CGFloat = 38
    public static let statementCompact: CGFloat = 44
    public static let statement: CGFloat = 68
}

extension Elevation {
    public static let tile = Elevation(color: .black.opacity(0.18), radius: 6, y: 3)
    public static let artwork = Elevation(color: .black.opacity(0.35), radius: 24, y: 12)
    public static let control = Elevation(color: .black.opacity(0.3), radius: 6, y: 2)
}

public enum FillOpacity {
    public static let hover: Double = 0.08
    public static let pressed: Double = 0.16
    public static let selected: Double = 0.14
    public static let selectedHover: Double = 0.2
    public static let selectedPressed: Double = 0.26
}

public enum Emphasis {
    public static let secondaryOnArtwork: Double = 0.75
}

public enum Stroke {
    public static let hairline: CGFloat = 0.5
}

public enum MotionDuration {
    public static let hover: TimeInterval = 0.15
    public static let quick: TimeInterval = 0.2
    public static let standard: TimeInterval = 0.35
}

public enum MotionCurve {
    public static let hover = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0, y: 0), endControlPoint: UnitPoint(x: 0.58, y: 1))
}
