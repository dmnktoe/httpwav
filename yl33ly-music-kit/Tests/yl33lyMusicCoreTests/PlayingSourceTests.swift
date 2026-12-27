import Testing
@testable import yl33lyMusicCore

@MainActor
struct PlayingSourceTests {
    private let added = SidebarItem.smart(.recentlyAdded)
    private let played = SidebarItem.smart(.recentlyPlayed)

    private func sources(sameOrder: SidebarItem?) -> [PlayingSource] {
        [added, played].map { PlayingSource(item: $0, hasSameOrder: $0 == sameOrder) }
    }

    @Test func theListInPlayingOrderWins() {
        #expect(PlayingSource.atStart(among: sources(sameOrder: played), selection: added) == played)
    }

    @Test func theOpenListWinsWhenNoOrderMatches() {
        #expect(PlayingSource.atStart(among: sources(sameOrder: nil), selection: played) == played)
        #expect(PlayingSource.atStart(among: sources(sameOrder: nil), selection: .home) == added)
    }

    @Test func theStartedListStaysWhenItsOrderChanges() {
        #expect(PlayingSource.current(among: sources(sameOrder: added), started: played) == played)
    }

    @Test func aStartedListThatNoLongerMatchesIsDropped() {
        #expect(PlayingSource.current(among: sources(sameOrder: played), started: .playlist("1")) == played)
        #expect(PlayingSource.current(among: [], started: played) == nil)
    }

    @Test func theRadioWinsOverThePausedList() {
        #expect(PlayingSource.current(among: sources(sameOrder: played), started: played, isRadioActive: true) == .radio)
        #expect(PlayingSource.current(among: sources(sameOrder: played), started: played) == played)
    }
}
