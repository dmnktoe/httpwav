import SwiftUI
import WidgetFeature
import WidgetKit

@main
struct yl33lyMusicWidgets: WidgetBundle {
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
