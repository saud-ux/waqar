# WAQAR source-catalog test starter

This is **real compilable Swift source** for the MP3Quran JSON shape, with a deliberately synthetic test fixture; it is not yet integrated with the Xcode app or live streaming. No network requests and no MP3 are included.

On Mac with Xcode's Swift command line tools:

```sh
cd research/starter-code
swiftc MP3QuranCatalogModels.swift MP3QuranCatalogModelTests.swift -o /tmp/waqar-catalog-tests
/tmp/waqar-catalog-tests catalog_fixture.json
```

Next work for Claude Code:

1. Read API docs and request the live catalog with `URLSession` and error handling, never silently substitute this fixture for actual data.
2. Match owner-selected names to returned reciter IDs and selected *Hafs murattal* `moshaf` IDs, reviewing duplicate variants and identity manually; display the owner-approved Arabic names. Do not claim Omar bin Diaa was matched automatically.
3. Restrict play/download to `availableSurahNumbers`, and validate `surah_total` versus the parsed set in diagnostics.
4. Validate the provider's current audio filename convention, returned `Content-Type`, status and actual bytes before deriving playable URLs from `server`. Never guess a CDN location in production.
5. Cache a last-known-good catalog with retrieval date, support airplane mode and stale-data/error UI. **A catalog alone is not locally cached audio.**
6. Verify terms and attribution requirements before audio is enabled; block media whose release status is not cleared.
7. Add integration tests on iPhone covering `AVPlayer`, user-triggered downloads, background audio policy, corrupted files, interrupted downloads, remove/re-download and available storage.

The synthetic fixture's `example.org` server MUST NOT be shipped as an actual audio URL.
