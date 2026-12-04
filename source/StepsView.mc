import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// The undone steps of a badge, one at a time (steps can be long). Each step's
// first line gets an empty checkbox so it reads as a discrete task. UP/DOWN
// scroll within a long step and page to the previous/next step at the ends:
//   • a SOLID triangle means there's more text in this step to scroll to
//   • an open chevron means pressing up/down moves to another step
// The badge's progress ring stays in the sub-display circle.
class StepsView extends WatchUi.View {

    private var mTaskSetId as Number;
    private var mUserId as Number;
    private var mDone as Number;
    private var mTotal as Number;
    private var mTitle as String;

    private var mStep as Number = 0;        // index of the current step
    private var mOffset as Number = 0;      // first visible wrapped line of the step
    private var mLineCount as Number = 0;   // wrapped-line count (set in onUpdate)
    private const VISIBLE = 4;
    private const LINE_H = 20;
    private const TOP_Y = 80;               // pushed below the sub-display circle
    private const TEXT_X = 28;              // left margin, past the checkbox column

    function initialize(taskSetId as Number, userId as Number, done as Number, total as Number, title as String) {
        View.initialize();
        mTaskSetId = taskSetId;
        mUserId = userId;
        mDone = done;
        mTotal = total;
        mTitle = title;
        gDash.fetchSteps(taskSetId, userId);
    }

    function scrollDown() as Void {
        var n = gDash.mSteps.size();
        if (n <= 0) { return; }
        if (mOffset + VISIBLE < mLineCount) {
            mOffset += 1;
        } else if (mStep < n - 1) {
            mStep += 1;
            mOffset = 0;
        }
        WatchUi.requestUpdate();
    }

    function scrollUp() as Void {
        var n = gDash.mSteps.size();
        if (n <= 0) { return; }
        if (mOffset > 0) {
            mOffset -= 1;
        } else if (mStep > 0) {
            mStep -= 1;
            mOffset = 0;
        }
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);

        dc.drawText(28, 16, Graphics.FONT_TINY, Fmt.clip(mTitle, 12),
                    Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        Draw.progressRing(dc, 146, 30, 27, mDone, mTotal);

        // Step counter sits in the blank area under the title (frees the bottom
        // so the down arrow can sit lower, away from the text).
        if (gDash.mStepsStatus.equals("ok") && gDash.mSteps.size() > 0) {
            dc.drawText(28, 40, Graphics.FONT_XTINY,
                        "Step " + (mStep + 1).format("%d") + "/" + gDash.mSteps.size().format("%d"),
                        Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        }

        var status = gDash.mStepsStatus;
        if (status.equals("loading")) {
            dc.drawText(88, 108, Graphics.FONT_SMALL, "Loading...",
                        Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }
        if (status.equals("error")) {
            dc.drawText(88, 108, Graphics.FONT_SMALL, "Couldn't load",
                        Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }
        var n = gDash.mSteps.size();
        if (n <= 0) {
            dc.drawText(88, 108, Graphics.FONT_MEDIUM, "All done!",
                        Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }
        if (mStep > n - 1) { mStep = n - 1; }

        // Wrap the current step and draw the visible window of lines, left-aligned.
        var text = Fmt.strOf((gDash.mSteps[mStep] as Dictionary)["text"]);
        var lines = Draw.wrap(dc, text, Graphics.FONT_TINY, 140);
        mLineCount = lines.size();
        if (mOffset > mLineCount - 1) { mOffset = (mLineCount > 0) ? mLineCount - 1 : 0; }

        // Empty checkbox marks the start of a step (only when its first line shows).
        if (mOffset == 0) {
            dc.setPenWidth(2);
            dc.drawRectangle(8, TOP_Y - 8, 15, 15);
            dc.setPenWidth(1);
        }

        for (var i = 0; i < VISIBLE; i += 1) {
            var li = mOffset + i;
            if (li >= mLineCount) { break; }
            dc.drawText(TEXT_X, TOP_Y + i * LINE_H, Graphics.FONT_TINY, lines[li],
                        Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        }

        // Up: more text above → triangle, else previous step → chevron.
        if (mOffset > 0) {
            Draw.triangleUp(dc, 88, 58);
        } else if (mStep > 0) {
            Draw.chevronUp(dc, 88, 58);
        }
        // Down: more text below → triangle, else next step → chevron. Pushed
        // lower (away from the last line) now that the counter moved up top.
        if (mOffset + VISIBLE < mLineCount) {
            Draw.triangleDown(dc, 88, 163);
        } else if (mStep < n - 1) {
            Draw.chevronDown(dc, 88, 163);
        }
    }
}

class StepsDelegate extends WatchUi.BehaviorDelegate {

    function initialize() {
        BehaviorDelegate.initialize();
    }

    function onPreviousPage() as Boolean {
        var v = cur();
        if (v != null) { v.scrollUp(); }
        return true;
    }

    function onNextPage() as Boolean {
        var v = cur();
        if (v != null) { v.scrollDown(); }
        return true;
    }

    private function cur() as StepsView? {
        var view = WatchUi.getCurrentView()[0];
        return (view instanceof StepsView) ? view as StepsView : null;
    }
}
