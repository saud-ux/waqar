# Phase 04: OFFICIAL GOV SOURCE ONLY
- Grounded in the Saudi government sources: https://risala.prh.gov.sa/ar/content/51 and https://ebook.moia.gov.sa/lib/book/77.
- Candidate JSON contains editorial-only material. NEVER ship it to production or remove the approval gates as a shortcut.
- Keep public_release.json empty until qualified human reviewer verifies all Arabic texts, repetitions, contexts, and distribution permissions.
- Distinguish the government's availability of the book from permission to redistribute or bundle texts.
- Quranic passages are references only; resolve only after Phase 05 verified Quran corpus.
- Track morning and evening independently. Never reset histories. Prayer-performance tracking is a separate feature.
- Do not modify established visual identity, approved notification texts, reciter lists or app navigation.
- Run: python3 progressive/phase-04/tools/check_adhkar_data.py && cd progressive/phase-04 && swift test --disable-sandbox --jobs 2
