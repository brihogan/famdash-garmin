import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

// Single shared data client, created at app start. Holds the last-fetched family
// snapshot and performs the (single in-flight) web request. Kept in a global so
// it survives view pushes/pops, mirroring voidlog's gSyncer pattern.
var gDash as DashClient?;

class FamDashApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state as Dictionary?) as Void {
    }

    function onStop(state as Dictionary?) as Void {
    }

    function getInitialView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] {
        if (gDash == null) {
            gDash = new DashClient();
        }
        // Paint last-good data instantly, then refresh over the air.
        gDash.loadCache();
        gDash.fetch();
        return [new KidsOverviewView(), new KidsOverviewDelegate()];
    }

    // Glance card shown in the watch's glance carousel; pressing START on it
    // launches the full app. Runs in a tiny separate context — keep it light.
    (:glance)
    function getGlanceView() as [WatchUi.GlanceView] or [WatchUi.GlanceView, WatchUi.GlanceViewDelegate] or Null {
        return [new FamDashGlanceView()];
    }
}
