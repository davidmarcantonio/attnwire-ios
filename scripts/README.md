# Build scripts

Run from any clone (they find the repo from their own location; override with `ATTN_REPO`).

| Script | What it does |
|---|---|
| `scripts/attn-test <branch> [xcodebuild args]` | Hard-resets the clone to `origin/<branch>`, runs `xcodebuild test`, prints `EXIT=`, `SHA=` (the commit tested), errors and pass count. Log goes to a `mktemp` file `/tmp/attn-XXXXXXXX`. `DEST=…` picks the simulator. |
| `scripts/attn-ship <branch> <title> <bodyfile>` | Runs AppTests + UITests and merges the PR into `feat/v1` only when green, only if the PR is a same-repo PR targeting `feat/v1`, and only the exact commit that was tested (`--match-head-commit`). |
| `scripts/attn-shots <dir>` | Exports screenshots from the newest test run as named PNGs. |
| `scripts/attn-testflight <branch>` | Archives `<branch>` with a unique build number and uploads it to TestFlight, signing with an App Store Connect API key (setup in the script header). No Xcode UI or Apple ID sign-in needed. |

Simulators used: iPhone 17e (iOS 26.5), iPhone 18 Pro and iPad Pro 13-inch (M5) (iOS 27.2).
Example: `DEST='platform=iOS Simulator,name=iPad Pro 13-inch (M5),OS=27.2' scripts/attn-test feat/v1 -only-testing:UITests/AccessibilityAuditTests`

## Trust model

`attn-test`, `attn-ship` and `attn-testflight` build the checked-out Xcode project, so its build phases and
test code run with the build box's user rights (gh token, ASC API key). Only run them on branches pushed
to this repo by its maintainer. Never point them at a fork PR or any branch from someone you don't trust;
`attn-ship` refuses fork PRs, but the build itself is the risk. Outside contributions get reviewed first and
land through a maintainer branch.


## App Review replies

`scripts/asc-listing review-notes --device "<model>" --os "iOS <x.y>"` writes only the App Review contact and
notes from `docs/appstore/metadata.json` (fills the `[DEVICE]` / `[iOS VERSION]` placeholders, refuses over 4000 bytes).
`scripts/asc-listing review-attach <file>` uploads a file, such as the screen recording App Review asks for, to
App Review Information. Neither one submits for review.
