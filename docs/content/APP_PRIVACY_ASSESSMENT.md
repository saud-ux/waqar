# WAQAR — App Privacy, privacy manifests, export compliance and location review (Phase 08)

**Status:** draft for the owner. App Store Connect answers are submitted **by the owner**; nothing here is submitted.
Based on the code on branch `phase-08` (stacked on `phase-07` and `phase-06`). Re-assess whenever a network feature,
SDK or new data type is added.

## 1. What the app does with data

| Data | Where it is used | Leaves the device? | Received by WAQAR or a partner? |
|---|---|---|---|
| Location (city-level fix, `kCLLocationAccuracyKilometer`) | Prayer times, time zone, city name | Coordinates go to **Apple's reverse geocoder** (`CLGeocoder`) to get the city and time zone | No. WAQAR has no server; Apple answers the request |
| Saved place (rounded for storage), manual city | Prayer calculation | No | No |
| Prayer tracker, khatma, bookmarks, reading position, settings | Local state; App Group snapshot for the widgets | No (App Group = this app and its widget only) | No |
| Notifications | Local notifications scheduled on the device | No (no push, no device token) | No |
| Quran text, font, city list, reciter catalogue | Bundled read-only resources | No | No |
| Beta feedback (D92): the text the user types in «المزيد ← رأيك يهمّنا», its kind, app version, iOS version, device model | Read by the owner to fix problems and plan features | **Yes, only when the user taps «إرسال»**, to the owner's Supabase project `waqar` (table `feedback`, EU Frankfurt). No name, account, location or app data is attached. Since D183 each note also carries a random reference made for that note alone (new for every note, tied to no person or device), kept on the phone so «ملاحظاتي» can ask for that note's status; the lookup returns the status only, never a message. Supabase's API logs see the IP address as for any HTTPS request | Yes: the owner. The key in the app can insert only, not read |
| Share-card backgrounds (D186) | Photos the owner adds on the feedback page, shown in «شارك» | **Nothing about the user is sent.** Opening «شارك» asks the owner's Supabase project `waqar` for the list of backgrounds and downloads new photos; the request carries only the key every copy of the app ships with. Supabase's API logs see the IP address as for any HTTPS request | No |
| Wallet adhkar cards (D187) | The seven cards in «بطاقات المحفظة» | **Nothing about the user is sent.** The screen loads the card pictures from waqar-cards.vercel.app, and tapping «Add to Apple Wallet» downloads the signed pass from there; no identifier is sent. The passes have no web service, barcode or location, so Wallet never contacts Waqar about them. Vercel sees the IP address as for any HTTPS request | No |
| Recitation audio | Streaming and downloads are **gated off** (no rights grants, decision G3) | Not today | Not today |

There are no accounts, no login, no analytics, no advertising, no crash-reporting SDK, no tracking and no
third-party SDK that sends data. Third-party code: the Adhan Swift package only, which computes prayer times locally.

## 2. App Privacy answer (owner decision): **Data Not Collected**

**Owner decision, 2026-10-27:** "Data Not Collected" (the geocoder request is treated as an Apple platform service).
The conservative alternative in caveat 1 was considered and not chosen.

Apple's definition: "collect" means transmitting data off the device in a way that allows the developer or its
third-party partners to access it for longer than needed to service the request in real time
([App privacy details](https://developer.apple.com/app-store/app-privacy-details/)). Data processed only on the device
is not collected.

**Why "Data Not Collected" fits:**
- WAQAR processes everything on the device and has no server.
- The only transmission is the `CLGeocoder` request. It goes to Apple's platform service to name the place and is not
  received or kept by WAQAR or a partner.

**Caveats for the owner to confirm:**
1. **Geocoder.** This reading treats the Apple geocoder request as a platform service, not collection by WAQAR.
   If you prefer the most conservative label, the alternative is "Coarse Location", used for App Functionality, not
   linked to the user and not used for tracking. Choose one; don't mix them.
2. **TestFlight.** Crash reports, screenshots and feedback from TestFlight testers are collected by Apple's TestFlight
   service, not by code in WAQAR.
3. **Re-assess before enabling** any of the following, because a third party would receive requests (at least the IP
   address and the requested file):
   - recitation streaming or downloads (MP3Quran or another host). **Done 2026-11-03 (D28):** a surah is requested from `cdn.mp3quran.net` only when the user taps play or download, so the host sees the IP and the file. No SDK and no identifier are involved, and nothing is sent by WAQAR, so the "Data Not Collected" answer stands. The privacy policy now says it;
   - remote adhan files;
   - analytics or crash SDKs;
   - any server.

**Beta feedback (D92, 2026-11-25).** Sending a message from «المزيد» is the first data WAQAR itself receives.
It is optional, user-initiated, infrequent and not part of the app's main functionality, which is Apple's
"optional disclosure" case for feedback forms, so "Data Not Collected" can stand. **Owner to confirm** in App Store
Connect; the conservative alternative is to declare "Other User Content" (App Functionality, not linked, no tracking).
The privacy policy must mention the feedback form, what it sends and where, before external testing.

**«ملاحظاتي» (D183, 2026-12-03).** The notes sent from a phone, and their last known status, are kept on that
phone only. The status lookup (`public.feedback_status`) sends the note references and receives a status for
each; it cannot return any message, and a reference is a random UUID per note, not an identifier of a person
or device. No change to the App Store privacy answers above.

**«رد فريق وقار» and its notification (D184, 2026-12-03).** The owner can reply to a note; the reply is
returned by the same lookup and shown under the note. For the notification, a phone that has sent a note asks
for notification permission (only if never asked), registers with Apple, and sends Apple's push address for
this app on this phone with the references of its own notes (`public.feedback_register_push`). The address is
stored in `public.feedback_push`, which neither the app's key nor the owner's board can read; only the reply
notification function reads it, to send that one reply. Deleting a note deletes its address. When the sender
opens «ملاحظاتي», the app reports which replies were opened (`public.feedback_reply_seen`), shown on the owner's
board as «فتحه المرسل». The push address is a per-app, per-phone address Apple issues for delivery; it is not
used to identify or track anyone. **Owner to confirm** in App Store Connect whether to declare it (the
conservative choice is "Device ID", App Functionality, not linked, no tracking).

**Tracking:** none, so no App Tracking Transparency prompt and no `NSUserTrackingUsageDescription`.

**Privacy policy:** a privacy policy URL is part of the App Store listing. It is not needed for this phase. Prepare it
before external testing or public release (Phase 12 checklist).

## 3. Privacy manifests (`PrivacyInfo.xcprivacy`)

Apple requires a privacy manifest declaring tracking, collected data and required-reason APIs
([Privacy manifest files](https://developer.apple.com/documentation/bundleresources/privacy-manifest-files),
[Describing use of required reason API](https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api)).
The reason codes below were checked against Apple's `NSPrivacyAccessedAPITypeReasons` documentation on 2026-10-27.

| Bundle | File | Tracking | Collected data | Required-reason APIs |
|---|---|---|---|---|
| App `com.saudux.waqar` | `App/PrivacyInfo.xcprivacy` | false, no domains | none | **UserDefaults**: `CA92.1` (app-only settings: `UserDefaults.standard`, `@AppStorage`) and `1C8F.1` (widget snapshot in `group.com.saudux.waqar`). **FileTimestamp**: `C617.1` (size of a downloaded file inside the app container, `OfflineLibrary` in `WaqarAudioPlaybackCore`) |
| Widget `com.saudux.waqar.widgets` | `Widgets/PrivacyInfo.xcprivacy` | false, no domains | none | **UserDefaults**: `1C8F.1` (reads the App Group snapshot) |

Notes:
- **C617.1 is declared even though the code path is unused.** The audio package is linked into the app, though its
  download path is gated off and the app never calls it. Apple's checks look at the binary, and declaring the accurate
  reason is safer than leaving a linked API undeclared.
- **No other required-reason API was found.** WAQAR sources (app, widget and the seven local packages, tests excluded)
  were scanned for boot time, disk space, active keyboards and other file-timestamp APIs; none is used. The remote
  Adhan package was reviewed separately and uses none.
- **Both manifests are copied by `project.yml`** as resources, listed explicitly once each.
  `scripts/ci_generate_project.sh` lints them. Once macOS CI runs, the iOS CI job will check both are inside the
  Release `.app` and `.appex`. **Not run yet:** Actions quota exhausted.
- `scripts/check_release_config.py` re-checks the codes and re-scans the sources on every run, and fails if a used
  category is undeclared.

## 4. Export compliance (encryption)

| Question | Finding in the code |
|---|---|
| Custom or proprietary cryptography? | None. No CryptoKit, CommonCrypto, OpenSSL or third-party crypto library. |
| Encryption used | Only what iOS provides: HTTPS/TLS inside Apple frameworks (`CLGeocoder`; `URLSession`/`AVPlayer` only if audio is enabled later). SQLite is used unencrypted. |
| Authentication or DRM | None. |

Apple's guidance: an app that uses only the encryption built into Apple's operating system qualifies for an exemption
and needs no export documentation
([Complying with encryption export regulations](https://developer.apple.com/documentation/security/complying-with-encryption-export-regulations),
[Export compliance documentation](https://developer.apple.com/help/app-store-connect/reference/app-information/export-compliance-documentation-for-encryption)).

**Owner decision X9, 2026-10-27: approved (exempt).** The key is added with the Phase 09 signing changes.

**Recommendation (owner decision X9):**
- Answer that WAQAR uses **no non-exempt encryption**. Once approved, Phase 09/10 can add
  `ITSAppUsesNonExemptEncryption = NO` to `App/Info.plist`, so App Store Connect stops asking for every build.
- Phase 08 does **not** add the key: it is a legal statement and needs the owner's confirmation.
- Revisit if any encryption beyond Apple's OS-provided TLS is ever added.

## 5. Location and background capability review

| Item | Finding | Verdict |
|---|---|---|
| Permission strings | `NSLocationWhenInUseUsageDescription` and `NSLocationAlwaysAndWhenInUseUsageDescription`, approved Arabic text (unchanged) | ✅ |
| When asked | Only after the user taps a choice in the first-launch sheet; While Using first, then at most one upgrade request to Always if the user chose travel updates | ✅ in-context |
| Fixes | One-shot `requestLocation()` at city accuracy, at most every 5 minutes in the foreground; no continuous GPS | ✅ |
| Background | No `UIBackgroundModes`. With Always and automatic mode only, significant-change monitoring lets iOS relaunch the app after a large move. It needs no background mode. | ✅ no extra capability |
| Manual city | Stops fixes and monitoring | ✅ |
| Denied or restricted | No repeated prompts; manual city and iOS Settings offered | ✅ |
| Other capabilities | App Groups, and Push Notifications on the app only for «رد فريق وقار» (D184). No background fetch or processing, no HealthKit, no iCloud | ✅ |

**Possible App Review question:** Always location. The app asks for it only after the user chooses travel updates, and
the Arabic text explains why. The behaviour itself needs device checks (Phase 10/12). Details:
[LOCATION_PRIVACY_REVIEW.md](LOCATION_PRIVACY_REVIEW.md).

## 6. Re-assessment triggers

Update this file, both manifests and the App Privacy answers before shipping any of these:
- network audio;
- any remote content;
- analytics, crash or ads SDKs;
- accounts or sync, or iCloud;
- new required-reason APIs (the checker flags them);
- a dependency that ships its own manifest.
