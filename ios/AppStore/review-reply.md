# Reply to App Review: Guideline 2.1, Information Needed

Apple rejected 1.0 (1) on Dec 4, 2026, asking for more information, not a fix. Paste the block below into **App Review Information → Notes** on the version page (it replaces the current notes; limit 4,000), attach the screen recording, then resubmit.

## Screen recording (you record this on your iPhone)

1. Settings → Control Center: make sure Screen Recording is in Control Center.
2. Start from the Home Screen. Start recording, then tap the Tax Forecaster icon so the launch is in the video.
3. Calculator tab: pick Single, enter $95,000 wages, choose California, set 401(k) to $10,000.
4. Results tab: scroll slowly through take-home pay, the bracket breakdown and the California section.
5. Open the IRA section and the contributions section, then "What it leaves out".
6. Stop recording (about 60 to 90 seconds is plenty). It saves to Photos.
7. AirDrop it to the Mac and use **Attachment → Choose File** on the version page, or attach it in "Reply to App Review" on the submission page.

## Notes

```text
1. SCREEN RECORDING
Attached: a recording on a physical iPhone running the latest iOS. It starts at app launch and shows the full user flow. The app has no accounts, login, user-generated content, purchases or paid features, so none of those flows exist.

2. PURPOSE AND AUDIENCE
Tax Forecaster is a free tax estimator for US workers, mainly employees with wage income, and California residents in particular. Before they file, people enter their wages, filing status and a few deductions and see their estimated federal income tax, Social Security and Medicare, California income tax and SDI, and their take-home pay. It also shows how much they can put in a 401(k), Traditional IRA or Roth IRA and how much that would save. It covers the 2025 tax law changes (tips, overtime, senior and car loan interest deductions) for tax years 2025 to 2027. The value is a quick, private answer to "what will I owe and what will I keep" without an account or sharing financial data.

3. HOW TO USE IT
No sign-in, setup, credentials or sample files are needed. Open the app. On the Calculator tab, choose a filing status, enter wages (for example $95,000), and optionally choose California and add 401(k) or other contributions. The Results tab updates right away with the estimate, bracket breakdown, IRA and contribution limits, and ways to lower tax.

4. EXTERNAL SERVICES
None. The app makes no network connections and uses no third-party SDKs, analytics, ads, authentication, payment or AI services. All calculations run on the device using tax tables built into the app, taken from public IRS and California Franchise Tax Board publications.

5. REGIONAL DIFFERENCES
The app works the same everywhere. It is offered only on the United States storefront because it estimates US federal and California tax.

6. REGULATED INDUSTRY
The app is an informational calculator. It does not prepare or file tax returns, give tax advice, handle money or connect to any financial account, so no license applies. It uses only public government tax figures and no protected third-party material. The app and its description state that results are estimates and not tax advice.
```

## Before you resubmit

- **Build:** in the Build section, remove 1.0 (1) and add 1.0 (2), the iOS 27 SDK build, once TestFlight shows it as processed.
- **Release:** the version is set to release automatically after approval, no earlier than Dec 4, 2026 9:00 PM. Change it if you'd rather release by hand.
- Then press **Update Review** (or "Resubmit to App Review" on the submission page).
