import Toybox.Application;
import Toybox.Communications;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// Fetches the read-only family snapshot from FamilyDash's device endpoint
//   GET <baseUrl>/api/device/dashboard   (header: X-Api-Key: <token>)
// and holds the parsed result for the views. The last successful response is
// cached to Application.Storage so the app shows real data the instant it opens,
// even before (or without) a network round-trip.
class DashClient {

    public var mFamily as String = "";
    public var mUsers as Array = [];          // Array<Dictionary>, one per family member
    public var mStatus as String = "idle";    // idle | loading | ok | error | nokey
    public var mError as String = "";
    public var mUpdated as String = "";       // "HH:MM" of last successful fetch
    public var mStale as Boolean = false;     // showing cached data, refresh in flight/failed
    private var mBusy as Boolean = false;

    // Lazily-fetched sub-resources (one open at a time): a badge's undone steps,
    // and a member's 7-day money/ticket history.
    public var mSteps as Array = [];
    public var mStepsStatus as String = "idle";    // idle | loading | ok | error
    public var mHistMoney as Array = [];
    public var mHistTickets as Array = [];
    public var mHistStatus as String = "idle";
    public var mAdjustStatus as String = "idle";   // idle | saving | ok | error
    private var mAdjustUserId as Number = 0;

    function initialize() {
    }

    // ── settings ────────────────────────────────────────────────────────────
    function apiKey() as String {
        var v = Application.Properties.getValue("apiKey");
        return (v == null) ? "" : v as String;
    }

    function baseUrl() as String {
        var v = Application.Properties.getValue("baseUrl");
        var s = (v == null) ? "" : v as String;
        if (s.length() == 0) {
            s = Config.DEFAULT_BASE_URL;
        }
        // Drop a trailing slash so we don't build "...//api/...".
        if (s.length() > 0 && s.substring(s.length() - 1, s.length()).equals("/")) {
            s = s.substring(0, s.length() - 1);
        }
        return s;
    }

    function url() as String {
        return baseUrl() + "/api/device/dashboard";
    }

    // ── fetch ───────────────────────────────────────────────────────────────
    function fetch() as Void {
        if (mBusy) {
            return;
        }
        // Offline preview: set the API key to "demo" (in Garmin Connect) to render
        // representative sample data without a server — handy for onboarding and
        // for screenshots in the simulator.
        if (apiKey().equals("demo")) {
            loadDemo();
            return;
        }
        if (apiKey().equals("")) {
            mStatus = "nokey";
            WatchUi.requestUpdate();
            return;
        }
        mBusy = true;
        // Keep showing whatever we have; just note a refresh is underway.
        if (mUsers.size() > 0) {
            mStale = true;
        } else {
            mStatus = "loading";
        }
        WatchUi.requestUpdate();

        var options = {
            :method => Communications.HTTP_REQUEST_METHOD_GET,
            :headers => { "X-Api-Key" => apiKey() },
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
        };
        Communications.makeWebRequest(url(), null, options, method(:onReceive));
    }

    function onReceive(code as Number, data as Dictionary or String or Null) as Void {
        mBusy = false;
        if (code == 200 && data != null && data instanceof Lang.Dictionary) {
            var d = data as Dictionary;
            mFamily = Fmt.strOf(d["family"]);
            var us = d["users"];
            mUsers = reorderKidsFirst((us == null) ? [] : us as Array);
            mStatus = "ok";
            mStale = false;
            mError = "";
            mUpdated = nowHHMM();
            Application.Storage.setValue("cache", d);
            Application.Storage.setValue("g_family", mFamily);   // tiny key for the glance
        } else {
            // Network/auth failure: surface the reason but keep any cached data
            // on screen (mStale stays true so the view can flag it).
            mStatus = "error";
            mError = errLabel(code);
        }
        WatchUi.requestUpdate();
    }

    // Repaint instantly from the last good response (called before fetch()).
    function loadCache() as Void {
        var d = Application.Storage.getValue("cache");
        if (d != null && d instanceof Lang.Dictionary) {
            var dd = d as Dictionary;
            mFamily = Fmt.strOf(dd["family"]);
            var us = dd["users"];
            mUsers = reorderKidsFirst((us == null) ? [] : us as Array);
            if (mUsers.size() > 0) {
                mStatus = "ok";
                mStale = true;   // cached until the live fetch confirms it
            }
        }
    }

    function userCount() as Number {
        return mUsers.size();
    }

    function userAt(i as Number) as Dictionary {
        return mUsers[i] as Dictionary;
    }

    // ── badge steps ─────────────────────────────────────────────────────────
    function fetchSteps(taskSetId as Number, userId as Number) as Void {
        mSteps = [];
        mStepsStatus = "loading";
        WatchUi.requestUpdate();
        if (apiKey().equals("demo")) { loadDemoSteps(); return; }
        var url = baseUrl() + "/api/device/taskset/" + taskSetId.format("%d") + "/steps?userId=" + userId.format("%d");
        var options = {
            :method => Communications.HTTP_REQUEST_METHOD_GET,
            :headers => { "X-Api-Key" => apiKey() },
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
        };
        Communications.makeWebRequest(url, null, options, method(:onSteps));
    }

    function onSteps(code as Number, data as Dictionary or String or Null) as Void {
        if (code == 200 && data != null && data instanceof Lang.Dictionary) {
            var s = (data as Dictionary)["steps"];
            mSteps = (s == null) ? [] : s as Array;
            mStepsStatus = "ok";
        } else {
            mStepsStatus = "error";
        }
        WatchUi.requestUpdate();
    }

    // ── money / ticket history ──────────────────────────────────────────────
    function fetchHistory(userId as Number) as Void {
        mHistMoney = [];
        mHistTickets = [];
        mHistStatus = "loading";
        WatchUi.requestUpdate();
        if (apiKey().equals("demo")) { loadDemoHistory(); return; }
        var url = baseUrl() + "/api/device/user/" + userId.format("%d") + "/history";
        var options = {
            :method => Communications.HTTP_REQUEST_METHOD_GET,
            :headers => { "X-Api-Key" => apiKey() },
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
        };
        Communications.makeWebRequest(url, null, options, method(:onHistory));
    }

    function onHistory(code as Number, data as Dictionary or String or Null) as Void {
        if (code == 200 && data != null && data instanceof Lang.Dictionary) {
            var d = data as Dictionary;
            var m = d["money"];
            var t = d["tickets"];
            mHistMoney = (m == null) ? [] : m as Array;
            mHistTickets = (t == null) ? [] : t as Array;
            mHistStatus = "ok";
        } else {
            mHistStatus = "error";
        }
        WatchUi.requestUpdate();
    }

    // ── ticket adjustment (write) ───────────────────────────────────────────
    function adjustTickets(userId as Number, delta as Number) as Void {
        mAdjustStatus = "saving";
        mAdjustUserId = userId;
        WatchUi.requestUpdate();
        if (apiKey().equals("demo")) {
            mAdjustStatus = "ok";
            WatchUi.requestUpdate();
            return;
        }
        var url = baseUrl() + "/api/device/user/" + userId.format("%d") + "/tickets";
        var options = {
            :method => Communications.HTTP_REQUEST_METHOD_POST,
            :headers => {
                "X-Api-Key" => apiKey(),
                "Content-Type" => Communications.REQUEST_CONTENT_TYPE_JSON
            },
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
        };
        Communications.makeWebRequest(url, { "delta" => delta }, options, method(:onAdjust));
    }

    function onAdjust(code as Number, data as Dictionary or String or Null) as Void {
        if (code == 200) {
            mAdjustStatus = "ok";
            // Refresh so the new balance + ledger show when the user backs out.
            fetch();
            fetchHistory(mAdjustUserId);
        } else {
            mAdjustStatus = "error";
        }
        WatchUi.requestUpdate();
    }

    private function loadDemoSteps() as Void {
        mSteps = [
            { "text" => "Learn basic kitchen safety when baking. Always use oven mitts or potholders, tie back long hair, wear close-fitting sleeves, and wash your hands with soap and water before you begin." },
            { "text" => "Bake a cake using both from scratch and with a mix. Which did you like better? Which is healthier for you?" },
            { "text" => "Make a yeast bread from scratch." }
        ];
        mStepsStatus = "ok";
        WatchUi.requestUpdate();
    }

    private function loadDemoHistory() as Void {
        mHistMoney = [
            { "reason" => "Allowance", "amountCents" => 500, "date" => "2026-06-20 09:00:00" },
            { "reason" => "Ice cream", "amountCents" => -250, "date" => "2026-06-19 15:30:00" },
            { "reason" => "Birthday gift", "amountCents" => 2000, "date" => "2026-06-15 12:00:00" }
        ];
        mHistTickets = [
            { "reason" => "Chore reward", "amount" => 3, "date" => "2026-06-20 08:00:00" },
            { "reason" => "Redeemed screen time", "amount" => -5, "date" => "2026-06-18 17:00:00" }
        ];
        mHistStatus = "ok";
        WatchUi.requestUpdate();
    }

    // Representative (fake) data for the "demo" key — no network, no real info.
    private function loadDemo() as Void {
        mFamily = "Demo Family";
        mUsers = reorderKidsFirst([
            { "name" => "Mom", "isParent" => true, "balanceCents" => 0,
              "tickets" => 0, "choreDone" => 0, "choreTotal" => 0, "trophies" => 0,
              "taskSets" => [], "activity" => "" },
            { "name" => "Ada", "isParent" => false, "balanceCents" => 1250,
              "tickets" => 8, "choreDone" => 3, "choreTotal" => 5, "trophies" => 2,
              "taskSets" => [
                  { "name" => "Baking Badge", "done" => 6, "total" => 9 },
                  { "name" => "Piano", "done" => 2, "total" => 4 } ],
              "activity" => "Finished dishes" },
            { "name" => "Ben", "isParent" => false, "balanceCents" => -150,
              "tickets" => 3, "choreDone" => 1, "choreTotal" => 4, "trophies" => 0,
              "taskSets" => [ { "name" => "Reading", "done" => 4, "total" => 10 } ],
              "activity" => "" }
        ]);
        mStatus = "ok";
        mStale = false;
        mUpdated = nowHHMM();
        WatchUi.requestUpdate();
    }

    // Kids first (in their existing order), then parents — so the carousel and
    // overview lead with the kids, with parents (Brian, then Sarah) trailing.
    private function reorderKidsFirst(arr as Array) as Array {
        var kids = [] as Array;
        var parents = [] as Array;
        for (var i = 0; i < arr.size(); i += 1) {
            var u = arr[i] as Dictionary;
            if (u["isParent"] == true) { parents.add(u); } else { kids.add(u); }
        }
        var out = [] as Array;
        for (var i = 0; i < kids.size(); i += 1) { out.add(kids[i]); }
        for (var i = 0; i < parents.size(); i += 1) { out.add(parents[i]); }
        return out;
    }

    // ── helpers ─────────────────────────────────────────────────────────────
    private function nowHHMM() as String {
        var c = System.getClockTime();
        return c.hour.format("%02d") + ":" + c.min.format("%02d");
    }

    // Short, human label for the common Communications error codes. Negative
    // codes are the BLE/transport failures; positive are HTTP statuses.
    private function errLabel(code as Number) as String {
        if (code == 401 || code == 403) { return "Bad API key"; }
        if (code == 404) { return "Not found (URL?)"; }
        if (code == 429) { return "Rate limited"; }
        if (code == -104 || code == -2) { return "No phone/internet"; }
        if (code == -300 || code == -400 || code == -1001) { return "Request failed"; }
        if (code >= 500) { return "Server error"; }
        return "Error " + code.format("%d");
    }
}
