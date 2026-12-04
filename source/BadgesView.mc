import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// Opened from the member detail's "Badges" row. Lists that member's task sets
// (badges / projects / awards) left-justified, sorted by most progress, with the
// selected row kept roughly centered (larger text) and neighbours scrolling
// above/below it — they're allowed to ride up near the sub-display circle.
// Regular chores are excluded (the device payload's taskSets never include them).
class BadgesView extends WatchUi.View {

    private var mIdx as Number;
    private var mBadges as Array;     // sorted copy of the member's taskSets
    private var mSel as Number = 0;
    private const CENTER_Y = 100;     // selected row, roughly mid-display
    private const STEP = 42;

    function initialize(idx as Number) {
        View.initialize();
        mIdx = idx;
        mBadges = sortByProgress(idx);
    }

    // Descending by completion ratio. Selection sort — the list is <= 10 items.
    private function sortByProgress(idx as Number) as Array {
        var raw = gDash.userAt(idx)["taskSets"];
        var src = (raw == null) ? [] : raw as Array;
        var list = [];
        for (var i = 0; i < src.size(); i += 1) { list.add(src[i]); }
        for (var a = 0; a < list.size(); a += 1) {
            var best = a;
            for (var b = a + 1; b < list.size(); b += 1) {
                if (permille(list[b]) > permille(list[best])) { best = b; }
            }
            if (best != a) {
                var tmp = list[a];
                list[a] = list[best];
                list[best] = tmp;
            }
        }
        return list;
    }

    private function permille(t as Dictionary) as Number {
        var total = Fmt.numOf(t["total"]);
        if (total <= 0) { return 0; }
        return (Fmt.numOf(t["done"]) * 1000) / total;
    }

    function move(delta as Number) as Void {
        var n = mBadges.size();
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

        // Kid name pinned at the top.
        var name = Fmt.strOf(gDash.userAt(mIdx)["name"]);
        dc.drawText(30, 14, Graphics.FONT_TINY, Fmt.clip(name, 12),
                    Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);

        var n = mBadges.size();
        if (n <= 0) {
            dc.drawText(88, 100, Graphics.FONT_SMALL, "No badges yet",
                        Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }

        // Selected centered (larger); neighbours scroll above/below.
        for (var off = -1; off <= 1; off += 1) {
            var idx = mSel + off;
            if (idx < 0 || idx >= n) { continue; }
            var t = mBadges[idx] as Dictionary;
            var rowY = CENTER_Y + off * STEP;
            var done = Fmt.numOf(t["done"]);
            var total = Fmt.numOf(t["total"]);
            var frac = done.format("%d") + "/" + total.format("%d");

            if (off == 0) {
                dc.fillRoundedRectangle(6, rowY - 13, 5, 26, 2);
                dc.drawText(18, rowY, Graphics.FONT_MEDIUM, Fmt.clip(Fmt.strOf(t["name"]), 11),
                            Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
                dc.drawText(158, rowY, Graphics.FONT_SMALL, frac,
                            Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
            } else {
                dc.drawText(20, rowY, Graphics.FONT_SMALL, Fmt.clip(Fmt.strOf(t["name"]), 12),
                            Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
                // The top row's fraction would run into the sub-display circle /
                // progress ring, so only the bottom neighbour shows its fraction.
                if (off > 0) {
                    dc.drawText(158, rowY, Graphics.FONT_SMALL, frac,
                                Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
                }
            }
        }

        // Selected badge's progress drawn as a ring in the sub-display circle —
        // mirrors the badge progress rings on the FamilyDash web dashboard.
        var sel = mBadges[mSel] as Dictionary;
        Draw.progressRing(dc, 146, 30, 27, Fmt.numOf(sel["done"]), Fmt.numOf(sel["total"]));

        dc.drawText(88, 166, Graphics.FONT_XTINY,
                    (mSel + 1).format("%d") + "/" + n.format("%d"),
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // Open the selected badge's undone-steps page.
    function openSelected() as Void {
        if (mBadges.size() <= 0) { return; }
        var b = mBadges[mSel] as Dictionary;
        WatchUi.pushView(
            new StepsView(Fmt.numOf(b["id"]), Fmt.numOf(gDash.userAt(mIdx)["id"]),
                          Fmt.numOf(b["done"]), Fmt.numOf(b["total"]), Fmt.strOf(b["name"])),
            new StepsDelegate(), WatchUi.SLIDE_LEFT);
    }
}

class BadgesDelegate extends WatchUi.BehaviorDelegate {

    function initialize() {
        BehaviorDelegate.initialize();
    }

    function onPreviousPage() as Boolean {
        var v = cur();
        if (v != null) { v.move(-1); }
        return true;
    }

    function onNextPage() as Boolean {
        var v = cur();
        if (v != null) { v.move(1); }
        return true;
    }

    function onSelect() as Boolean {          // START -> open the badge's steps
        var v = cur();
        if (v != null) { v.openSelected(); }
        return true;
    }

    private function cur() as BadgesView? {
        var view = WatchUi.getCurrentView()[0];
        return (view instanceof BadgesView) ? view as BadgesView : null;
    }
}
