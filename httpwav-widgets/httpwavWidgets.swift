import SwiftUI
import WidgetFeature
import WidgetKit

@main
struct httpwavWidgets: WidgetBundle {
    var body: some Widget {
        NowPlayingWidget()
        MostPlayedWidget()
        MixWidget()
        FavoritesWidget()
        ContinueListeningWidget()
        ListeningWeekWidget()
        ListeningTodayWidget()
        PlaybackControls().body
    }
}
