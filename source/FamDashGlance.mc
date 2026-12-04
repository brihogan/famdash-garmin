import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// Glance card. Pressing START on it launches the full app. Shows the app name
// and, once the app has fetched at least once, the family name. Reads only a
// tiny Storage string (`g_family`) to stay within the glance's memory budget —
// never the full cached payload.
(:glance)
class FamDashGlanceView extends WatchUi.GlanceView {

    function initialize() {
        GlanceView.initialize();
    }

    function onUpdate(dc as Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);

        var fam = Application.Storage.getValue("g_family");
        var sub = (fam == null) ? "Family dashboard" : fam as String;

        var h = dc.getHeight();
        dc.drawText(6, h / 3, Graphics.FONT_GLANCE, "FamDash",
                    Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.drawText(6, (2 * h) / 3, Graphics.FONT_GLANCE, sub,
                    Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}
