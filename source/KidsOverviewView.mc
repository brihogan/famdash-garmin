import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// The app's home screen: every kid and their bank balance, all on one screen.
// Press DOWN (or START) to drop into the full member carousel.
class KidsOverviewView extends WatchUi.View {

    private const MAX_KIDS = 4;

    function initialize() {
        View.initialize();
    }

    function onUpdate(dc as Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);

        var header = gDash.mFamily.equals("") ? "FamDash" : gDash.mFamily;
        if (gDash.mStale) { header = header + " *"; }
        dc.drawText(16, 22, Graphics.FONT_XTINY, Fmt.clip(header, 12),
                    Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);

        var n = gDash.userCount();
        if (n <= 0) {
            var msg = "Loading...";
            if (gDash.mStatus.equals("nokey")) { msg = "Set API key in\nGarmin Connect"; }
            else if (gDash.mStatus.equals("error")) { msg = gDash.mError; }
            dc.drawText(88, 100, Graphics.FONT_SMALL, msg,
                        Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }

        // Kids only (they lead mUsers after the kids-first reorder), in a 2x2 grid
        // below the sub-display circle: name + whole-dollar amount (no $, no cents).
        var shown = 0;
        for (var i = 0; i < n && shown < MAX_KIDS; i += 1) {
            var u = gDash.userAt(i);
            if (u["isParent"] == true) { continue; }
            var nameX = (shown % 2 == 0) ? 14 : 96;     // left / right column
            var amtX  = (shown % 2 == 0) ? 86 : 168;    // amount right-edge per column
            var ry    = (shown < 2) ? 86 : 134;          // top / bottom row
            dc.drawText(nameX, ry, Graphics.FONT_TINY, Fmt.clip(Fmt.strOf(u["name"]), 8),
                        Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
            dc.drawText(amtX, ry, Graphics.FONT_TINY, (Fmt.numOf(u["balanceCents"]) / 100).format("%d"),
                        Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
            shown += 1;
        }

        dc.drawText(88, 166, Graphics.FONT_XTINY, "DOWN = list",
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}

class KidsOverviewDelegate extends WatchUi.BehaviorDelegate {

    function initialize() {
        BehaviorDelegate.initialize();
    }

    function onNextPage() as Boolean {   // DOWN -> member carousel
        openList();
        return true;
    }

    function onSelect() as Boolean {     // START -> member carousel
        openList();
        return true;
    }

    private function openList() as Void {
        if (gDash.userCount() <= 0) { return; }
        var v = new ListView();
        WatchUi.pushView(v, new ListDelegate(v), WatchUi.SLIDE_UP);
    }
}
