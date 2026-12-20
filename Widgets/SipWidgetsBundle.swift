import SwiftUI
import WidgetKit

@main
struct SipWidgetsBundle: WidgetBundle {
    var body: some Widget {
        SipTodayWidget()
        SipReefWidget()
        SipForecastWidget()
        SipLiveActivity()
        AddGlassControl()
        AddBottleControl()
        PauseRemindersControl()
        PourControl()
        ScanControl()
        DrinkCameraControl()
    }
}
