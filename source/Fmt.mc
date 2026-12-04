import Toybox.Lang;

// Small formatting helpers shared by the views. JSON values arrive as
// Number/String/Null; these coerce defensively so a missing field never crashes
// a draw pass.
module Fmt {

    function numOf(v) as Number {
        if (v == null) { return 0; }
        if (v instanceof Lang.Float) { return (v as Float).toNumber(); }
        return v as Number;
    }

    function strOf(v) as String {
        return (v == null) ? "" : v as String;
    }

    // Cents -> "$3.50" / "-$1.20".
    function money(cents as Number) as String {
        var neg = cents < 0;
        var c = neg ? -cents : cents;
        return (neg ? "-$" : "$") + (c / 100).format("%d") + "." + (c % 100).format("%02d");
    }

    // First letter of a name, uppercased, for the sub-display badge.
    function initial(name as String) as String {
        if (name == null || name.length() == 0) { return "?"; }
        return name.substring(0, 1).toUpper();
    }

    // Truncate with an ellipsis so long task-set names don't overrun the screen.
    function clip(s as String, max as Number) as String {
        if (s == null) { return ""; }
        if (s.length() <= max) { return s; }
        return s.substring(0, max - 1) + ".";
    }
}
