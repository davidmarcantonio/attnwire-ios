# App Store listing

- `metadata.json` is the source of truth for the listing text, URLs, categories and App Review notes.
- `scripts/asc-listing status | push | screenshots <dir>` syncs it to App Store Connect with the App Store Connect API key on the build Mac. It never submits for review, changes the version string, picks a build, or touches pricing.
- Support and privacy pages: source in `docs/appstore/site/`, published from the public repo `davidmarcantonio/attnwire` (GitHub Pages): https://davidmarcantonio.github.io/attnwire/ and `/privacy/`. `App/AppLinks.swift` links to the same URLs.

## What the API can't do (App Store Connect web UI)

1. **App Privacy**: Data Not Collected. The public API has no endpoint for the privacy questionnaire.
2. **Pricing and availability**: Free; choose territories.
3. **EU Digital Services Act trader status** (Business > agreements / App Information), if distributing in the EU.
4. **Build selection and Submit for Review**: after the 1.0 build is uploaded and approved by David.

## Before submitting

- Written permission from the HuggingNews operator to show its content (Guideline 5.2.2); add it to the App Review notes.
- App Review contact email and phone in `metadata.json` (`FILL_IN`).
- Bump `MARKETING_VERSION` to 1.0 (David approves), upload with `scripts/attn-testflight`.
