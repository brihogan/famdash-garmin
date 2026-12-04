import Toybox.Lang;

// Compiled-in fallback for the dashboard base URL. The user can override both
// the URL and the API key from Garmin Connect (Settings -> FamDash) without a
// rebuild — see resources/settings/settings.xml. The fixed read endpoint is
// `<baseUrl>/api/device/dashboard` (added to FamilyDash in routes/device.js).
module Config {
    const DEFAULT_BASE_URL = "https://dash.straychips.com";
}
