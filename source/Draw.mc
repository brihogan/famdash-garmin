import Toybox.Graphics;
import Toybox.Lang;

// Shared drawing helpers. Callers set the foreground colour (white) before
// calling; these only manage pen width / geometry.
module Draw {

    // Circular progress in the sub-display circle: a full track plus a clockwise
    // arc from 12 o'clock for done/total, percentage in the centre. Mirrors the
    // badge progress rings on the FamilyDash web dashboard.
    function progressRing(dc as Graphics.Dc, cx as Number, cy as Number, r as Number, done as Number, total as Number) as Void {
        var pct = (total > 0) ? (done * 100) / total : 0;
        dc.setPenWidth(3);
        dc.drawCircle(cx, cy, r);
        if (done > 0 && total > 0) {
            dc.setPenWidth(8);
            var sweep = (done * 360) / total;
            if (sweep >= 360) {
                dc.drawCircle(cx, cy, r);
            } else {
                var end = 90 - sweep;
                while (end < 0) { end += 360; }
                dc.drawArc(cx, cy, r, Graphics.ARC_CLOCKWISE, 90, end);
            }
        }
        dc.setPenWidth(1);
        dc.drawText(cx, cy, Graphics.FONT_TINY, pct.format("%d") + "%",
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // Filled triangles — "there's more text in this item to scroll to".
    function triangleUp(dc as Graphics.Dc, cx as Number, cy as Number) as Void {
        dc.fillPolygon([[cx - 8, cy + 5], [cx, cy - 5], [cx + 8, cy + 5]]);
    }

    function triangleDown(dc as Graphics.Dc, cx as Number, cy as Number) as Void {
        dc.fillPolygon([[cx - 8, cy - 5], [cx, cy + 5], [cx + 8, cy - 5]]);
    }

    // Open chevrons — "pressing up/down moves to the previous/next item".
    function chevronUp(dc as Graphics.Dc, cx as Number, cy as Number) as Void {
        dc.setPenWidth(3);
        dc.drawLine(cx - 9, cy + 4, cx, cy - 5);
        dc.drawLine(cx, cy - 5, cx + 9, cy + 4);
        dc.setPenWidth(1);
    }

    function chevronDown(dc as Graphics.Dc, cx as Number, cy as Number) as Void {
        dc.setPenWidth(3);
        dc.drawLine(cx - 9, cy - 4, cx, cy + 5);
        dc.drawLine(cx, cy + 5, cx + 9, cy - 4);
        dc.setPenWidth(1);
    }

    // Split a string into words (Monkey C's String has no split()).
    function words(s as String) as Array<String> {
        var out = [] as Array<String>;
        var cur = "";
        for (var i = 0; i < s.length(); i += 1) {
            var ch = s.substring(i, i + 1);
            if (ch.equals(" ") || ch.equals("\n") || ch.equals("\t")) {
                if (!cur.equals("")) { out.add(cur); cur = ""; }
            } else {
                cur += ch;
            }
        }
        if (!cur.equals("")) { out.add(cur); }
        return out;
    }

    // Greedy word-wrap into lines no wider than maxWidth pixels in `font`.
    function wrap(dc as Graphics.Dc, text as String, font, maxWidth as Number) as Array<String> {
        var ws = words(text);
        var lines = [] as Array<String>;
        var cur = "";
        for (var i = 0; i < ws.size(); i += 1) {
            var test = cur.equals("") ? ws[i] : cur + " " + ws[i];
            if (dc.getTextWidthInPixels(test, font) <= maxWidth) {
                cur = test;
            } else {
                if (!cur.equals("")) { lines.add(cur); }
                cur = ws[i];
            }
        }
        if (!cur.equals("")) { lines.add(cur); }
        return lines;
    }
}
