// OpenBSD-specific defaults overrides
pref("browser.shell.checkDefaultBrowser", false);
// no API key in this build
pref("browser.safebrowsing.enabled", false);
pref("browser.safebrowsing.malware.enabled", false);
pref("spellchecker.dictionary_path", "${LOCALBASE}/share/mozilla-dicts/");
pref("network.trr.mode", 5);
pref("media.webrtc.hw.h264.enabled", true);
