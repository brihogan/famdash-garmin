import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// Home screen: a vertical, selectable list of family members. The focused member
// sits centered with a money/tickets subtitle and a left marker; their initial
// renders in the upper-right sub-display circle. UP/DOWN move the selection,
// START opens the per-member detail, MENU (UP-hold) refreshes.
class ListView extends WatchUi.View {

    private var mSel as Number = 0;
    private const STEP = 52;
    private const CENTER_Y = 92;

    function initialize() {
        View.initialize();
    }

    function selected() as Number {
        return mSel;
    }

    function move(delta as Number) as Void {
        var n = gDash.userCount();
        if (n <= 0) { return; }
        mSel = mSel + delta;
        if (mSel < 0) { mSel = 0; }
        if (mSel > n - 1) { mSel = n - 1; }
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);

        var n = gDash.userCount();

        // Family name, top-left (kept clear of the sub-display circle).
        var header = gDash.mFamily.equals("") ? "FamDash" : gDash.mFamily;
        if (gDash.mStale) { header = header + " *"; }
        // x=30 so the octagon's rounded top-left corner doesn't clip the title.
        dc.drawText(30, 16, Graphics.FONT_XTINY, Fmt.clip(header, 13),
                    Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);

        if (n <= 0) {
            drawEmptyState(dc);
            return;
        }
        if (mSel > n - 1) { mSel = n - 1; }

        // Up to three slots: previous / selected / next.
        for (var off = -1; off <= 1; off += 1) {
            var idx = mSel + off;
            if (idx < 0 || idx >= n) { continue; }
            var u = gDash.userAt(idx);
            var sy = CENTER_Y + off * STEP;
            var name = Fmt.strOf(u["name"]);

            if (off == 0) {
                dc.fillRoundedRectangle(8, sy - 20, 6, 42, 3);   // selection marker
                dc.drawText(24, sy - 9, Graphics.FONT_LARGE, Fmt.clip(name, 10),
                            Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
                dc.drawText(26, sy + 20, Graphics.FONT_TINY, statLine(u),
                            Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
            } else {
                dc.drawText(24, sy, Graphics.FONT_MEDIUM, Fmt.clip(name, 12),
                            Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
            }
        }

        // Mask the sub-display area, then draw the selected member's initial in it.
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.fillRectangle(108, 0, 68, 60);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(146, 30, Graphics.FONT_NUMBER_MILD, Fmt.initial(Fmt.strOf(gDash.userAt(mSel)["name"])),
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // Hint, bottom (plain ASCII — the built-in font has no arrow/dot glyphs).
        dc.drawText(88, 166, Graphics.FONT_XTINY,
                    (mSel + 1).format("%d") + "/" + n.format("%d") + "   START open",
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // "$3.50  5t  2/4" — money, ticket count, today's chores (when any).
    private function statLine(u as Dictionary) as String {
        var s = Fmt.money(Fmt.numOf(u["balanceCents"]));
        s = s + "  " + Fmt.numOf(u["tickets"]).format("%d") + "t";
        var ct = Fmt.numOf(u["choreTotal"]);
        if (ct > 0) {
            s = s + "  " + Fmt.numOf(u["choreDone"]).format("%d") + "/" + ct.format("%d");
        }
        return s;
    }

    private function drawEmptyState(dc as Dc) as Void {
        var msg = "Loading...";
        if (gDash.mStatus.equals("nokey")) {
            msg = "Set API key in\nGarmin Connect";
        } else if (gDash.mStatus.equals("error")) {
            msg = gDash.mError;
        }
        dc.drawText(88, 92, Graphics.FONT_SMALL, msg,
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.drawText(88, 150, Graphics.FONT_XTINY, "MENU retry",
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}

class ListDelegate extends WatchUi.BehaviorDelegate {

    private var mView as ListView;

    function initialize(view as ListView) {
        BehaviorDelegate.initialize();
        mView = view;
    }

    function onPreviousPage() as Boolean {   // UP (pop back to the overview at the top)
        if (mView.selected() == 0) {
            WatchUi.popView(WatchUi.SLIDE_DOWN);
        } else {
            mView.move(-1);
        }
        return true;
    }

    function onNextPage() as Boolean {        // DOWN
        mView.move(1);
        return true;
    }

    function onSelect() as Boolean {          // START -> member menu
        if (gDash.userCount() > 0) {
            var i = mView.selected();
            WatchUi.pushView(new MemberDetailView(i), new MemberDetailDelegate(), WatchUi.SLIDE_LEFT);
        }
        return true;
    }

    function onMenu() as Boolean {            // MENU / UP-hold -> refresh
        gDash.fetch();
        return true;
    }
}
