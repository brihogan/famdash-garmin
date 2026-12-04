import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// Last-7-days transaction history as a centred carousel. For tickets the list
// leads with two action rows — "Remove tickets" then "Add tickets" — above the
// history; selecting one opens the counter stepper. Money has no actions.
class HistoryView extends WatchUi.View {

    private var mUserId as Number;
    private var mType as String;     // "money" | "tickets"
    private var mName as String;
    private var mSel as Number = 0;
    private const CENTER_Y = 102;
    private const STEP = 42;

    function initialize(userId as Number, type as String, name as String) {
        View.initialize();
        mUserId = userId;
        mType = type;
        mName = name;
        gDash.fetchHistory(userId);
    }

    function userId() as Number { return mUserId; }
    function name() as String { return mName; }

    private function rows() as Array {
        return mType.equals("money") ? gDash.mHistMoney : gDash.mHistTickets;
    }
    private function actionCount() as Number {
        return mType.equals("tickets") ? 2 : 0;   // Remove, Add
    }
    private function total() as Number {
        return actionCount() + rows().size();
    }

    function move(delta as Number) as Void {
        var n = total();
        if (n <= 0) { return; }
        mSel = mSel + delta;
        if (mSel < 0) { mSel = 0; }
        if (mSel > n - 1) { mSel = n - 1; }
        WatchUi.requestUpdate();
    }

    // START on an action row opens the stepper; on a transaction it does nothing.
    function activate() as Void {
        if (mSel < actionCount()) {
            var mode = (mSel == 0) ? "remove" : "add";
            WatchUi.pushView(new TicketStepperView(mUserId, mName, mode),
                             new TicketStepperDelegate(), WatchUi.SLIDE_LEFT);
        }
    }

    private function amountStr(tx as Dictionary) as String {
        if (mType.equals("money")) {
            var c = Fmt.numOf(tx["amountCents"]);
            return (c > 0 ? "+" : "") + Fmt.money(c);
        }
        var a = Fmt.numOf(tx["amount"]);
        return (a > 0 ? "+" : "") + a.format("%d");
    }

    // "YYYY-MM-DD HH:MM:SS" -> "MM-DD".
    private function dateStr(tx as Dictionary) as String {
        var d = Fmt.strOf(tx["date"]);
        return (d.length() >= 10) ? d.substring(5, 10) : d;
    }

    function onUpdate(dc as Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);

        var heading = Fmt.clip(mName, 8) + (mType.equals("money") ? "  Money" : "  Tickets");
        dc.drawText(28, 16, Graphics.FONT_TINY, heading,
                    Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);

        var status = gDash.mHistStatus;
        if (status.equals("loading")) {
            dc.drawText(88, 104, Graphics.FONT_SMALL, "Loading...",
                        Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }
        if (status.equals("error")) {
            dc.drawText(88, 104, Graphics.FONT_SMALL, "Couldn't load",
                        Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }

        var n = total();
        if (n <= 0) {
            dc.drawText(88, 104, Graphics.FONT_SMALL, "No activity (7d)",
                        Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }
        if (mSel > n - 1) { mSel = n - 1; }
        var ac = actionCount();

        for (var off = -1; off <= 1; off += 1) {
            var idx = mSel + off;
            if (idx < 0 || idx >= n) { continue; }
            var ry = CENTER_Y + off * STEP;
            var sel = (off == 0);

            if (idx < ac) {
                // Action row.
                var label = (idx == 0) ? "Remove tickets" : "Add tickets";
                if (sel) {
                    dc.fillRoundedRectangle(8, ry - 14, 6, 28, 2);
                    dc.drawText(24, ry, Graphics.FONT_MEDIUM, label,
                                Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
                } else {
                    dc.drawText(24, ry, Graphics.FONT_SMALL, label,
                                Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
                }
            } else {
                // Transaction row.
                var tx = rows()[idx - ac] as Dictionary;
                if (sel) {
                    dc.fillRoundedRectangle(8, ry - 17, 6, 38, 2);
                    dc.drawText(24, ry - 9, Graphics.FONT_SMALL, Fmt.clip(Fmt.strOf(tx["reason"]), 13),
                                Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
                    dc.drawText(162, ry - 9, Graphics.FONT_SMALL, amountStr(tx),
                                Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
                    dc.drawText(26, ry + 14, Graphics.FONT_XTINY, dateStr(tx),
                                Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
                } else {
                    dc.drawText(24, ry, Graphics.FONT_SMALL, Fmt.clip(Fmt.strOf(tx["reason"]), 13),
                                Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
                    // Top neighbour's amount would run into the circle, so only the
                    // bottom neighbour shows its amount.
                    if (off > 0) {
                        dc.drawText(162, ry, Graphics.FONT_SMALL, amountStr(tx),
                                    Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
                    }
                }
            }
        }

        dc.drawText(88, 166, Graphics.FONT_XTINY, (mSel + 1).format("%d") + "/" + n.format("%d"),
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}

class HistoryDelegate extends WatchUi.BehaviorDelegate {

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

    function onSelect() as Boolean {
        var v = cur();
        if (v != null) { v.activate(); }
        return true;
    }

    private function cur() as HistoryView? {
        var view = WatchUi.getCurrentView()[0];
        return (view instanceof HistoryView) ? view as HistoryView : null;
    }
}
