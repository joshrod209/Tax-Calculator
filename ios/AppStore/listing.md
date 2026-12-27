# Tax Forecaster: App Store listing

Copy each block into App Store Connect as is. The numbers in brackets are Apple's character limits.

## App Information

### Name [30]
```text
Tax Forecaster
```

### Subtitle [30]
```text
Estimate tax and take-home pay
```

- **Primary category:** Finance
- **Secondary category:** none
- **Content rights:** No, it doesn't contain, show or access third-party content.
- **Age rating:** answer None or No to every question. That gives 4+.

## Pricing and Availability

- **Price:** Free
- **Availability:** United States only. The app covers US federal and California tax, and staying out of EU storefronts also means you don't need to file a trader status for the EU.

## App Privacy

- **Data collection:** "No, we do not collect data from this app." The App Store label will read "Data Not Collected".
- **Privacy Policy URL:** https://joshrod209.github.io/Tax-Calculator/privacy.html

## Version 1.1

### Promotional text [170]
```text
See your 2026 tax before you file, then plan ahead for 2027. Covers the deductions for tips, overtime, car loan interest and people 65 and older.
```

### Description [4000]
```text
Tax Forecaster shows what you'll owe and what you'll take home. Check your 2026 tax before you file, then switch to 2027 and plan the year ahead.

Enter your wages, filing status and a few deductions, and the estimate updates as you go: federal income tax, Social Security and Medicare, plus California income tax and SDI if you choose California.

SEE WHERE YOUR PAY GOES
• Take-home pay after taxes and what you set aside for retirement and health accounts
• Your federal tax bracket, how far you are from the next one, and the tax in each bracket
• California tax with its own bracket breakdown, exemption credits and the renter's credit
• Your federal effective tax rate

SAVE ON TAXES
• How much of a Traditional IRA you can deduct at your income, how much can go in a Roth IRA, and how to split between them
• 401(k) and 403(b) limits for your age, including the larger catch-up at 60 to 63 and the Roth catch-up rule for higher earners
• Ways to lower your tax, with the savings for each

NEWER DEDUCTIONS AND CREDITS
• The deductions for tips and overtime pay
• The $6,000 senior deduction at 65 and older
• The car loan interest deduction
• Cash gifts to charity for people who take the standard deduction, new for 2026
• The child tax credit: $2,200 per child for 2026, $2,300 for 2027

FITS YOUR SITUATION
• Tax years 2026 and 2027, plus 2025 if you need to look back
• Single, married filing jointly, married filing separately and head of household
• Pensions, IRA withdrawals and Social Security benefits
• HSA, FSA, health insurance premiums, student loan interest and educator expenses

PRIVATE BY DESIGN
No account, no ads and no tracking. Everything you enter stays on your iPhone, and the app works offline.

Tax Forecaster gives estimates from published IRS and California FTB figures. California hasn't published its 2027 tax brackets yet, so 2027 California estimates use the 2026 brackets. The app doesn't count itemized deductions, child care credits, the Earned Income Credit, or investment and self-employment income. It isn't tax advice, so check with a tax professional before acting on the results.
```

### What's New in This Version [4000]
```text
Tax Forecaster now remembers your entries, so your numbers are there when you come back. They're saved only on your iPhone, and Reset All Fields clears them.
```

### Keywords [100]
```text
calculator,income,salary,paycheck,federal,california,IRA,Roth,401k,bracket,deduction,retirement,HSA
```

- **Support URL:** https://joshrod209.github.io/Tax-Calculator/
- **Marketing URL:** leave blank, or use the support URL
- **Copyright:** 2026 followed by your name as the seller
- **Screenshots:** on the version page, open the App Previews and Screenshots tab (it only shows in a wide window) and pick "iPhone with Dynamic Island". If that slot asks for 6.1"/6.3" sizes, upload the five files in `Screenshots/iPhone 6.3` (1206 × 2622). If it asks for 6.9", use `Screenshots/iPhone 6.9` (1320 × 2868). Upload them in numbered order. Don't drop them in the Header or Search Results boxes: those take wide banners.
- **Build:** version 1.1. Run `ios/scripts/set-build-number.sh` right before archiving, then pick that build here once TestFlight shows it as processed.

## App Review Information

- **Sign-in required:** No
- **Contact:** your name, phone and email. Only Apple sees these.

### Notes
```text
No sign-in or account. On the Calculator tab, choose a filing status and enter wages; the Results tab updates right away. Everything is calculated on the device and the app makes no network connections. Figures come from IRS and California FTB publications for tax years 2025 to 2027.
```

Encryption is already answered in the app (it uses none that needs reporting), so App Store Connect won't ask about export compliance.
