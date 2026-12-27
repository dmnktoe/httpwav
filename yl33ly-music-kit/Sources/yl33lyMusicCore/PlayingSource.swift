public struct PlayingSource: Equatable {
    public let item: SidebarItem
    public let hasSameOrder: Bool

    public init(item: SidebarItem, hasSameOrder: Bool) {
        self.item = item
        self.hasSameOrder = hasSameOrder
    }

    public static func atStart(among sources: [PlayingSource], selection: SidebarItem?) -> SidebarItem? {
        let sameOrder = sources.filter(\.hasSameOrder)
        let closest = sameOrder.isEmpty ? sources : sameOrder
        return (closest.first { $0.item == selection } ?? closest.first)?.item
    }

    public static func current(
        among sources: [PlayingSource], started: SidebarItem?, isRadioActive: Bool = false
    ) -> SidebarItem? {
        if isRadioActive { return .radio }
        return sources.first { $0.item == started }?.item ?? atStart(among: sources, selection: nil)
    }
}
