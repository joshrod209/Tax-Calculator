# Tax Calculator for iOS

A native SwiftUI app (iOS 17+) that gives the same federal (and California) tax estimate as the web app.

- `TaxEngine/` is a Swift package that ports `lib/` (`data.ts`, `utils.ts`, `ira-calculations.ts`, `tax-calculations.ts` and `state-tax.ts`). It uses `Double` and does the arithmetic in the same order as the TypeScript, so both engines give the same results down to the float.
- `TaxCalculator/` holds the app: an input form with a live summary bar, and a Results tab that shows take-home pay, the breakdown, credits, IRA eligibility and savings tips.
- Form entries are saved to `Application Support/inputs.json` (`InputStore` in `TaxEngine/`) when the app leaves the screen, and are kept out of backups. Reset deletes the file.
- `project.yml` is the XcodeGen spec. `TaxCalculator.xcodeproj` is generated from it, so run `xcodegen generate` after you add or remove files.

## Keeping the two engines in sync

`fixtures/tax-cases.json` at the repo root lists shared cases. Both test suites read it:

```bash
npm test                               # TypeScript engine
cd ios/TaxEngine && swift test         # Swift engine (macOS host)
```

To change a tax figure, edit `lib/data.ts` **and** `TaxEngine/Sources/TaxEngine/TaxYearData.swift` (state figures: `lib/state-tax.ts` and `StateTax.swift`), then add or adjust a fixture case.

California's 2026 figures are final and match FTB's [2026 indexing memo](https://www.caltax.org/regulatory-issues/ftb/2026-PIT-Indexing-Memo.pdf) (SDI comes from EDD). The 2027 figures repeat 2026 until FTB indexes them in fall 2027.

## Build and run

```bash
cd ios
xcodegen generate
xcodebuild -project TaxCalculator.xcodeproj -scheme TaxCalculator \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' test
```

Before each archive for TestFlight or the App Store, run `./scripts/set-build-number.sh`. It sets the build number to the local date and time (`YYYYMMDDHHMM`) in both `project.yml` and the project file, so every upload sorts above the last one. It refuses a number that isn't higher than the current one.

Debug builds accept two launch arguments that make screenshots reproducible:

```bash
xcrun simctl launch booted com.joshrod209.TaxCalculator \
  -prefillInputs '{"year":2026,"filingStatus":"marriedJointly","grossIncome":150000,"numChildren":2}' \
  -initialTab results
```
