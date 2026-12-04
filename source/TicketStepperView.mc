import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// Counter stepper for adding/removing tickets (voidlog-style). UP/DOWN change the
// amount; START asks to confirm (mis-tap guard), START again submits the write.
// After it saves, BACK returns to the tickets page (which refreshes).
class TicketStepperView extends WatchUi.View {

    private var mUserId as Number;
    private var mKidName as String;
    private var mMode as String;        // "add" | "remove"
    private var mCount as Number = 1;
    private var mConfirming as Boolean = false;

    function initialize(userId as Number, kidName as String, mode as String) {
        View.initialize();
        mUserId = userId;
        mKidName = kidName;
        mMode = mode;
        gDash.mAdjustStatus = "idle";
    }

    function bump(delta as Number) as Void {
        if (mConfirming || !gDash.mAdjustStatus.equals("idle")) { return; }
        mCount = mCount + delta;
        if (mCount < 1) { mCount = 1; }
        if (mCount > 99) { mCount = 99; }
        WatchUi.requestUpdate();
    }

    // START pressed. First press arms the confirm; second press submits.
    function onSelectPressed() as Void {
        if (!gDash.mAdjustStatus.equals("idle")) { return; }  // saving / done
        if (!mConfirming) {
            mConfirming = true;
            WatchUi.requestUpdate();
        } else {
            var delta = mMode.equals("remove") ? -mCount : mCount;
            gDash.adjustTickets(mUserId, delta);
        }
    }

    // BACK pressed while confirming cancels the confirm (returns true = consumed).
    function cancelConfirm() as Boolean {
        if (mConfirming && gDash.mAdjustStatus.equals("idle")) {
            mConfirming = false;
            WatchUi.requestUpdate();
            return true;
        }
        return false;
    }

    function onUpdate(dc as Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);

        var status = gDash.mAdjustStatus;
        if (status.equals("saving")) {
            dc.drawText(88, 88, Graphics.FONT_MEDIUM, "Saving...",
                        Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }
        if (status.equals("ok")) {
            dc.drawText(88, 84, Graphics.FONT_LARGE, "Saved!",
                        Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            dc.drawText(88, 132, Graphics.FONT_XTINY, "BACK to return",
                        Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }
        if (status.equals("error")) {
            dc.drawText(88, 84, Graphics.FONT_MEDIUM, "Failed",
                        Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            dc.drawText(88, 132, Graphics.FONT_XTINY, "BACK to return",
                        Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }

        // Title left-justified so it clears the sub-display circle.
        var verb = mMode.equals("add") ? "Add" : "Remove";
        dc.drawText(18, 20, Graphics.FONT_XTINY, verb + " - " + Fmt.clip(mKidName, 9),
                    Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);

        // Up/down chevrons stacked on the far left (like voidlog) — UP/DOWN change
        // the count. Hidden while confirming (UP/DOWN are inactive then).
        if (!mConfirming) {
            dc.setPenWidth(3);
            dc.drawLine(4, 91, 14, 84);    dc.drawLine(14, 84, 24, 91);     // up
            dc.drawLine(4, 109, 14, 116);  dc.drawLine(14, 116, 24, 109);   // down
            dc.setPenWidth(1);
        }

        // Big count in the middle.
        dc.drawText(88, 96, Graphics.FONT_NUMBER_THAI_HOT, mCount.format("%d"),
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        var hint = mConfirming ? "START=yes   BACK=no" : "START";
        // y=150 (not lower) so the ends clear the rounded bottom corners.
        dc.drawText(88, 150, Graphics.FONT_XTINY, hint,
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}

class TicketStepperDelegate extends WatchUi.BehaviorDelegate {

    function initialize() {
        BehaviorDelegate.initialize();
    }

    function onPreviousPage() as Boolean {   // UP -> +1
        var v = cur();
        if (v != null) { v.bump(1); }
        return true;
    }

    function onNextPage() as Boolean {        // DOWN -> -1
        var v = cur();
        if (v != null) { v.bump(-1); }
        return true;
    }

    function onSelect() as Boolean {
        var v = cur();
        if (v != null) { v.onSelectPressed(); }
        return true;
    }

    function onBack() as Boolean {
        var v = cur();
        if (v != null && v.cancelConfirm()) { return true; }  // consumed the confirm
        return false;                                          // otherwise pop the view
    }

    private function cur() as TicketStepperView? {
        var view = WatchUi.getCurrentView()[0];
        return (view instanceof TicketStepperView) ? view as TicketStepperView : null;
    }
}
