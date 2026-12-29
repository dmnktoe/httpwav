import Foundation
import Testing
import NowPlayingShare

@Suite("Widget links")
struct WidgetLinkTests {
    @Test("Every link survives the trip through its URL", arguments: [
        WidgetLink.nowPlaying, .mostPlayed, .statistics, .album("a1b2c3"), .album("al/bum id&x=1"),
    ])
    func roundTrip(link: WidgetLink) throws {
        let url = try #require(link.url)
        #expect(WidgetLink(url: url) == link)
    }

    @Test("Other schemes, unknown pages and albums without an ID are ignored")
    func rejectsForeignURLs() throws {
        for string in ["https://now-playing", "httpwav://queue", "httpwav://album", "httpwav://album?id="] {
            let url = try #require(URL(string: string))
            #expect(WidgetLink(url: url) == nil)
        }
    }
}
