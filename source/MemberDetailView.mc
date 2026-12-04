import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// Kid detail: black background, white text, the kid's name pinned at the top.
// A short selectable list — Money, Tickets, Badges — with the selected row kept
// roughly centered and the others scrolling above/below it (same feel as the
// badges page). UP/DOWN move the selection; START on Badges opens the badges
// sub-page (Money/Tickets are display-only for now).
class MemberDetailView extends WatchUi.View {

    private var mIdx as Number;
    private var mSel as Number = 0;     // 0 = money, 1 = tickets, 2 = badges
    private const ROWS = 3;
    private const CENTER_Y = 100;
    private const STEP = 40;

    function initialize(idx as Number) {
        View.initialize();
        mIdx = idx;
    }

    function idx() as Number { return mIdx; }
    function selectedRow() as Number { return mSel; }

    function move(delta as Number) as Void {
        mSel = mSel + delta;
        if (mSel < 0) { mSel = 0; }
        if (mSel > ROWS - 1) { mSel = ROWS - 1; }
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);

        var u = gDash.userAt(mIdx);
        var name = Fmt.strOf(u["name"]);

        // Name pinned at the top; initial in the sub-display circle.
        dc.drawText(30, 18, Graphics.FONT_SMALL, Fmt.clip(name, 11),
                    Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.drawText(146, 30, Graphics.FONT_NUMBER_MILD, Fmt.initial(name),
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        var sets = u["taskSets"];
        var badgeCount = (sets == null) ? 0 : (sets as Array).size();
        var labels = ["Money", "Tickets", "Badges"];
        var values = [
            Fmt.money(Fmt.numOf(u["balanceCents"])),
            Fmt.numOf(u["tickets"]).format("%d"),
            badgeCount.format("%d"),
        ];

        // Selected row centered; the others scroll above/below.
        for (var off = -1; off <= 1; off += 1) {
            var i = mSel + off;
            if (i < 0 || i >= ROWS) { continue; }
            var ry = CENTER_Y + off * STEP;
            if (off == 0) {
                dc.fillRoundedRectangle(8, ry - 14, 6, 28, 2);
            }
            dc.drawText(24, ry, Graphics.FONT_MEDIUM, labels[i],
                        Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
            // The top row's value would run into the sub-display circle, so it's
            // hidden until the row scrolls down clear of the circle.
            if (off != -1) {
                dc.drawText(160, ry, Graphics.FONT_MEDIUM, values[i],
                            Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
            }
        }
    }
}

class MemberDetailDelegate extends WatchUi.BehaviorDelegate {

    function initialize() {
        BehaviorDelegate.initialize();
    }

    function onPreviousPage() as Boolean {   // UP
        var v = cur();
        if (v != null) { v.move(-1); }
        return true;
    }

    function onNextPage() as Boolean {        // DOWN
        var v = cur();
        if (v != null) { v.move(1); }
        return true;
    }

    function onSelect() as Boolean {          // START
        var v = cur();
        if (v == null) { return true; }
        var row = v.selectedRow();
        var uid = Fmt.numOf(gDash.userAt(v.idx())["id"]);
        var name = Fmt.strOf(gDash.userAt(v.idx())["name"]);
        if (row == 2) {                                    // Badges
            WatchUi.pushView(new BadgesView(v.idx()), new BadgesDelegate(), WatchUi.SLIDE_LEFT);
        } else if (row == 0) {                             // Money history
            WatchUi.pushView(new HistoryView(uid, "money", name), new HistoryDelegate(), WatchUi.SLIDE_LEFT);
        } else {                                           // Tickets history
            WatchUi.pushView(new HistoryView(uid, "tickets", name), new HistoryDelegate(), WatchUi.SLIDE_LEFT);
        }
        return true;
    }

    private function cur() as MemberDetailView? {
        var view = WatchUi.getCurrentView()[0];
        return (view instanceof MemberDetailView) ? view as MemberDetailView : null;
    }
}
