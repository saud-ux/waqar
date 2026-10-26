# Claude Code — WAQAR VERIFIED SOURCE RESEARCH ADDENDUM
Date: 2026-10-26. This folder includes research and links, **not redistributable MP3 assets or proof of author permissions**.

Read `research/WAQAR_RESEARCH_SOURCES_AR.md` and `research/WAQAR_AUDIO_SOURCE_CATALOG.json` before adding Quran text, tilawah, adhan, prayer times, or adhkar. Read `03_SOURCE_AND_RIGHTS.md` for the project's release gate.

IMPLEMENT:
- MP3Quran V3 catalog parser from `https://www.mp3quran.net/api/v3/reciters?language=ar`. DO NOT invent immutable MP3 links or assume all reciters have all surahs; match `moshaf[].surah_list` and require correct Hafs version. Prefer `AVPlayer` and local user-requested downloads. Handle source outages, partial sets, retries, checksums, storage and deletion.
- Support selected 5 Quran reciters exactly. Omar bin Diaa may correspond to Omar bin Diaa Aldeen; DO NOT change owner display name or import Spotify/Apple Music recordings without licensing/identity confirmation. Missing authorized recordings must not pretend to be playable.
- MP3Quran site explicitly grants material/link reuse, but capture a copy of the exact usage statement, provide source attribution and validate each selected media variant before production.
- Nasser Al-Qatami / Yasser Al-Dosari adhan recording pages on Islamweb are references only: Islamweb current terms restrict public redistribution without prior written permission. DO NOT embed, crop or stream their recordings from this source in WAQAR without clearance. Use default iOS notification sound or authorized substitute as needed, preserving owner choice for when authorized tracks become available.
- Apple custom local notification sound: <30 seconds, compatible CAF/WAV/AIFF codec, local file. iOS cannot promise full auto adhan while app is terminated/locked. In-app full adhan can be user-initiated from cleared track.
- King Fahd Quran Complex developer resources for Hafs verse text and Muyassar Tafsir; Tanzil CC BY 3.0 verbatim with attribution as fallback. Do not treat a verse font as a Medina Mushaf page image.
- Adhan Swift under MIT for offline calculation + qibla + sunnah times, with Saudi reference QA checks and location fallback.
- Avoid unverified religious content and license assumptions.

REQUIRED ARTIFACTS IN CODE REPO:
1) Sources/Services/QuranAudioCatalogService.swift
2) Sources/Services/QuranAudioDownloadService.swift
3) Sources/Services/PrayerTimeService.swift
4) Sources/Services/NotificationAudioService.swift
5) Resources/licenses/CONTENT_MANIFEST.csv
6) Tests for unavailable surah, locked/terminated notification sound limitation, location change and offline fallback, wrong CDN content types, free disk space, attribution and permissions

Prioritize real functionality. Do not alter owner-approved UI/branding/icon/notification wording.
