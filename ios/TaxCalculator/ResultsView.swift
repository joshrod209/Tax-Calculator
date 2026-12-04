import SwiftUI
import TaxEngine

struct ResultsView: View {
    @Environment(CalculatorModel.self) private var model
    @State private var headerGone = false

    var body: some View {
        ScrollView {
            GlowPageHeader(title: "Your Estimate", eyebrow: coverageLine(model.inputs), scrolledAway: $headerGone)
                // Lines up with the Calculator tab's header, over the cards' text
                .padding(.horizontal, 32)
                .padding(.top, 8)
            if let result = model.result {
                VStack(spacing: 16) {
                    SummaryCard(result: result)
                    BreakdownCard(result: result, breakdown: model.bracketBreakdown, caBreakdown: model.californiaBreakdown)
                    if let rec = model.iraRecommendation {
                        IRACard(
                            title: "Traditional IRA Eligibility",
                            contribution: model.inputs.iraContributions,
                            info: result.iraDeductionInfo,
                            markedNonDeductible: model.inputs.isNonDeductibleIRA,
                            recommendation: rec,
                            isSpouse: false,
                            year: model.inputs.year
                        )
                    }
                    if model.isJoint, let rec = model.spouseIRARecommendation, let info = result.spouseIraDeductionInfo {
                        IRACard(
                            title: "Spouse IRA",
                            contribution: model.inputs.spouseIraContributions,
                            info: info,
                            markedNonDeductible: model.inputs.isSpouseNonDeductibleIRA,
                            recommendation: rec,
                            isSpouse: true,
                            year: model.inputs.year
                        )
                    }
                    SavingsTipsCard(result: result, iraMarkedNonDeductible: model.inputs.isNonDeductibleIRA)
                    LeftOutCard(california: model.inputs.state == .CA)

                    // Results and IRA suggestions read like advice, so say plainly what they are
                    Text("These are estimates based on published IRS\(model.inputs.state == .CA ? " and FTB" : "") figures, not tax or financial advice. Your actual tax and IRA limits depend on your full return, so check with a tax professional before acting on them.")
                        .font(.footnote)
                        .foregroundStyle(Color.glowDim)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 16)
                        .padding(.top, 4)
                }
                .padding()
            } else {
                ContentUnavailableView(
                    "Ready to Calculate",
                    systemImage: "chart.pie",
                    description: Text("Enter your filing status and income to see your tax estimate.")
                )
                .padding(.top, 60)
            }
        }
        .background(Color.glowGround)
        .glowPageChrome("Your Estimate", showTitle: headerGone)
    }
}

struct SummaryCard: View {
    let result: TaxCalculationResult
    @Environment(\.dynamicTypeSize) private var typeSize
    /// Scales with Dynamic Type, so the number never ends up smaller than its label
    @ScaledMetric(relativeTo: .largeTitle) private var heroSize: CGFloat = 44

    private var stats: [(label: String, value: String, id: String)] {
        var s: [(String, String, String)] = [
            (result.netIncomeTax < 0 ? "Federal Refund" : "Federal Tax Owed", formatMoney(abs(result.netIncomeTax)), "totalTax"),
            // Counts federal tax only, so it says so (California has its own tiles)
            ("Federal Effective Rate", formatPercentage(result.effectiveRate), "effectiveRate")
        ]
        if result.stateTax != nil {
            s.append(("California Income Tax", formatMoney(result.stateIncomeTax), "stateIncomeTax"))
            s.append(("CA SDI", formatMoney(result.statePayrollTax), "statePayrollTax"))
        }
        return s.map { (label: $0.0, value: $0.1, id: $0.2) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Estimated Take-Home Pay")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.glowDim)
                Text(formatMoney(result.takeHomePay))
                    .font(.system(size: heroSize, weight: .medium))
                    .tracking(-0.9)
                    .monospacedDigit()
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .contentTransition(.numericText())
                    .accessibilityIdentifier("takeHomePay")
            }
            // Two tiles per row normally; one per row at accessibility text sizes
            let columns = typeSize.isAccessibilitySize
                ? [GridItem(.flexible())]
                : [GridItem(.flexible(), spacing: 12), GridItem(.flexible())]
            LazyVGrid(columns: columns, alignment: .leading, spacing: 12) {
                ForEach(stats, id: \.id) { stat in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(stat.label).font(.caption).foregroundStyle(Color.glowDim)
                        Text(stat.value)
                            .font(.title3.weight(.semibold)).monospacedDigit()
                            .lineLimit(1).minimumScaleFactor(0.6)
                            .accessibilityIdentifier(stat.id)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .foregroundStyle(Color.glowInk)
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glowRim(22)
        .animation(.snappy, value: result.takeHomePay)
    }
}

struct BreakdownCard: View {
    @Environment(CalculatorModel.self) private var model
    let result: TaxCalculationResult
    let breakdown: [TaxBracketBreakdown]
    let caBreakdown: [TaxBracketBreakdown]
    @State private var showBrackets = false
    @State private var showCABrackets = false

    private var hasCredits: Bool { result.dependentCredit > 0 || result.refundableChildCredit > 0 }
    private var hasNonWageIncome: Bool { result.pensionIncome > 0 || result.socialSecurityBenefits > 0 }

    /// "46% of $30,000 in benefits"
    private var benefitDetail: String {
        let benefits = result.socialSecurityBenefits
        guard result.taxableSocialSecurity > 0 else { return "None of \(formatMoney(benefits)) is taxed at this income" }
        let share = result.taxableSocialSecurity / benefits
        return "\(Int((share * 100).rounded()))% of \(formatMoney(benefits)) in benefits" +
            (share >= 0.85 - 1e-9 ? ", the most that's taxed" : "")
    }

    var body: some View {
        Card(title: "Calculation Breakdown", systemImage: "list.bullet.rectangle") {
            VStack(spacing: 10) {
                if result.grossIncome > 0 || !hasNonWageIncome {
                    AmountRow(label: "Wages", value: formatMoney(result.grossIncome))
                }
                if result.pensionIncome > 0 {
                    AmountRow(label: "Pensions & IRA Withdrawals", value: formatMoney(result.pensionIncome))
                }
                if result.socialSecurityBenefits > 0 {
                    AmountRow(label: "Social Security, Taxable Part", value: formatMoney(result.taxableSocialSecurity))
                        .accessibilityIdentifier("taxableSocialSecurity")
                    Text(benefitDetail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                if result.totalDeductions > 0 {
                    AmountRow(label: "Pre-Tax Deductions", value: "−" + formatMoney(result.totalDeductions))
                    if result.rothCatchUpContributions > 0 {
                        Text("Not the \(formatMoney(result.rothCatchUpContributions)) Roth catch-up, which is taxed now")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                AmountRow(label: "Standard Deduction", value: "−" + formatMoney(result.standardDeduction))
                if result.seniorDeduction > 0 {
                    AmountRow(label: "Senior Deduction (65+)", value: "−" + formatMoney(result.seniorDeduction))
                }
                if result.tipsDeduction > 0 {
                    AmountRow(label: "No Tax on Tips", value: "−" + formatMoney(result.tipsDeduction))
                }
                if result.overtimeDeduction > 0 {
                    AmountRow(label: "No Tax on Overtime", value: "−" + formatMoney(result.overtimeDeduction))
                }
                if result.carLoanInterestDeduction > 0 {
                    AmountRow(label: "Car Loan Interest", value: "−" + formatMoney(result.carLoanInterestDeduction))
                }
                if result.charitableDeduction > 0 {
                    AmountRow(label: "Charitable Donations", value: "−" + formatMoney(result.charitableDeduction))
                }
                Divider()
                AmountRow(label: "Taxable Income", value: formatMoney(result.taxableIncome), emphasized: true)
            }

            VStack(spacing: 10) {
                if let position = model.bracketPositionInfo {
                    BracketMeter(position: position)
                }
                if hasCredits {
                    AmountRow(label: "Tax Before Credits", value: formatMoney(result.taxBeforeCredits))
                }
                if result.dependentCredit > 0 {
                    AmountRow(label: "Child & Dependent Credits", value: "−" + formatMoney(result.dependentCredit), valueColor: .positive)
                        .accessibilityIdentifier("dependentCredit")
                }
                if result.refundableChildCredit > 0 {
                    AmountRow(label: "Refundable Child Credit", value: "−" + formatMoney(result.refundableChildCredit), valueColor: .positive)
                        .accessibilityIdentifier("refundableChildCredit")
                }
                Divider()
                AmountRow(
                    label: result.netIncomeTax < 0 ? "Income Tax Refund" : "Income Tax Owed",
                    value: formatMoney(abs(result.netIncomeTax)),
                    emphasized: true,
                    valueColor: result.netIncomeTax < 0 ? .positive : .primary
                )
            }
            .padding(14)
            .background(Color.glowRaised, in: RoundedRectangle(cornerRadius: 11, style: .continuous))

            if !breakdown.isEmpty {
                BracketDisclosure(title: "Federal Bracket Breakdown", breakdown: breakdown, isExpanded: $showBrackets)
            }

            VStack(spacing: 10) {
                AmountRow(label: "Social Security (6.2%)", value: formatMoney(result.socialSecurityTax))
                AmountRow(
                    label: result.medicareTax > result.payrollWages * 0.0145 + 0.005 ? "Medicare (1.45% + 0.9%)" : "Medicare (1.45%)",
                    value: formatMoney(result.medicareTax)
                )
                Divider()
                AmountRow(label: "Payroll Tax", value: formatMoney(result.payrollTax), emphasized: true)
                    .accessibilityIdentifier("payrollTax")
                if hasNonWageIncome {
                    Text("Only wages owe payroll tax. Pensions and Social Security don't.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(14)
            .background(Color.glowRaised, in: RoundedRectangle(cornerRadius: 11, style: .continuous))

            if let ca = result.stateTax {
                VStack(spacing: 10) {
                    AmountRow(label: "California Taxable Income", value: formatMoney(ca.taxableIncome))
                    AmountRow(label: "California Tax (\(formatPercentage(ca.marginalRate)) bracket)", value: formatMoney(ca.taxBeforeCredits))
                    if ca.exemptionCredits > 0 {
                        AmountRow(label: "Exemption Credits", value: "−" + formatMoney(ca.exemptionCredits), valueColor: .positive)
                    }
                    if ca.rentersCredit > 0 {
                        AmountRow(label: "Renter's Credit", value: "−" + formatMoney(ca.rentersCredit), valueColor: .positive)
                    }
                    if ca.surtax > 0 {
                        AmountRow(label: "Behavioral Health Tax (1% over $1M)", value: formatMoney(ca.surtax))
                    }
                    Divider()
                    AmountRow(label: "California Income Tax", value: formatMoney(ca.incomeTax), emphasized: true)
                        .accessibilityIdentifier("caIncomeTax")
                    AmountRow(
                        label: result.payrollWages > 0
                            ? "CA SDI (\(formatPercentage(ca.disabilityInsurance / result.payrollWages * 100)))"
                            : "CA SDI (Only on Wages)",
                        value: formatMoney(ca.disabilityInsurance)
                    )
                    if result.taxableSocialSecurity > 0 {
                        Text("California doesn't tax Social Security, so the \(formatMoney(result.taxableSocialSecurity)) taxed federally is left out.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    if isCaliforniaProvisional(model.inputs.year) {
                        Text("California hasn't published \(String(model.inputs.year.rawValue)) brackets yet, so this uses the latest published ones.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(14)
                .background(Color.glowRaised, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            }

            if !caBreakdown.isEmpty {
                BracketDisclosure(title: "California Bracket Breakdown", breakdown: caBreakdown, isExpanded: $showCABrackets)
            }
        }
    }
}

/// Tax owed in each bracket the taxable income reaches, behind a disclosure.
struct BracketDisclosure: View {
    let title: String
    let breakdown: [TaxBracketBreakdown]
    @Binding var isExpanded: Bool

    /// "22%" for whole rates, "9.3%" for California's decimal ones
    private func rateLabel(_ rate: Double) -> String {
        let p = rate * 100
        return abs(p - p.rounded()) < 0.001 ? "\(Int(p.rounded()))%" : String(format: "%.1f%%", p)
    }

    var body: some View {
        DisclosureGroup(title, isExpanded: $isExpanded) {
            VStack(spacing: 8) {
                ForEach(breakdown) { b in
                    HStack(alignment: .firstTextBaseline) {
                        Text(rateLabel(b.rate))
                            .fontWeight(.semibold)
                            .foregroundStyle(b.isActive ? Color.action : .primary)
                            .frame(width: 52, alignment: .leading)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(formatMoney(b.incomeInBracket)).monospacedDigit()
                            Text("\(formatMoney(b.min)) – \(b.isTopBracket ? "∞" : formatMoney(b.max))")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(formatMoney(b.taxInBracket)).fontWeight(.semibold).monospacedDigit()
                    }
                    .font(.subheadline)
                    .padding(.vertical, 4)
                }
                Divider()
                AmountRow(
                    label: "Total (before credits)",
                    value: formatMoney(breakdown.reduce(0) { $0 + $1.taxInBracket }),
                    emphasized: true
                )
            }
            .padding(.top, 8)
        }
        .font(.subheadline.weight(.semibold))
        .tint(.primary)
    }
}

struct IRACard: View {
    let title: String
    let contribution: Double
    let info: IRADeductionInfo
    let markedNonDeductible: Bool
    let recommendation: IRARecommendation
    let isSpouse: Bool
    let year: TaxYear

    private var rec: IRAContributionRecommendations { recommendation.recommendations }
    private var tint: Color { .gray }
    /// No pay from work to contribute from (pensions and Social Security don't count)
    private var noCompensation: Bool { rec.globalLimit <= 0 }

    var body: some View {
        Card(title: title, systemImage: "info.circle") {
            if contribution > 0 {
                VStack(alignment: .leading, spacing: 4) {
                    Text(isSpouse ? "Spouse Deductible Amount" : "Your Deductible Amount")
                        .font(.subheadline.weight(.semibold))
                    Text(formatMoney(markedNonDeductible ? 0 : info.deductibleAmount))
                        .font(.title3.weight(.semibold))
                    status
                        .font(.caption)
                }
            } else if !isSpouse {
                // Nothing entered yet: say what's possible instead of "$0, fully deductible"
                VStack(alignment: .leading, spacing: 4) {
                    Text(eligibilitySummary)
                        .font(.subheadline.weight(.semibold))
                    if !noCompensation {
                        Text("Enter a contribution on the Calculator tab to see your deduction.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            if !markedNonDeductible {
                let steps = iraCoaching(rec, year: year, estimatedTaxSavings: recommendation.estimatedTaxSavings, isSpouse: isSpouse)
                Callout(tint: tint) {
                    Text("What to do").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    ForEach(steps, id: \.self) { step in
                        Text(step).font(.caption)
                    }
                }
            }
        }
    }

    private var eligibilitySummary: String {
        if noCompensation { return "No IRA room without earned income" }
        if info.isNonDeductible { return "A Traditional IRA isn't deductible at your income" }
        if info.isPartiallyDeductible { return "A Traditional IRA is partly deductible at your income" }
        return "You can deduct up to \(formatMoney(info.maxContribution)) in a Traditional IRA"
    }

    @ViewBuilder private var status: some View {
        if markedNonDeductible {
            Text("Non-deductible contribution (marked by you)").foregroundStyle(.secondary)
        } else if noCompensation {
            Text("Needs earned income").foregroundStyle(.secondary)
        } else if info.isFullyDeductible {
            Label("Fully deductible", systemImage: "checkmark").foregroundStyle(Color.positive)
        } else if info.isPartiallyDeductible {
            Label("Partially deductible", systemImage: "exclamationmark.triangle").foregroundStyle(Color.caution)
        } else if info.isNonDeductible {
            Label("Not deductible", systemImage: "xmark").foregroundStyle(Color.negative)
        }
    }
}

/// Common parts of a return the estimate doesn't count (matches leftOut in components/ResultsSection.tsx)
struct LeftOutCard: View {
    let california: Bool

    private var items: [(title: String, detail: String)] {
        [
            ("Itemized Deductions", "Mortgage interest and state and local taxes. If you itemize, you may owe less."),
            ("Child Care", "The dependent care FSA and the child and dependent care credit."),
            ("Credits for Lower Incomes",
             "The Earned Income Credit and the Saver's Credit\(california ? ", plus CalEITC and the Young Child Tax Credit" : "")."),
            ("Investment & Self-Employment Income", "Interest, dividends, capital gains, and freelance or business income.")
        ]
    }

    var body: some View {
        Card(title: "What It Leaves Out", systemImage: "info.circle") {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(items, id: \.title) { item in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.title).font(.subheadline.weight(.semibold))
                        Text(item.detail).font(.caption).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .accessibilityIdentifier("leftOut")
    }
}

struct SavingsTipsCard: View {
    let result: TaxCalculationResult
    let iraMarkedNonDeductible: Bool

    private func has(_ s: PotentialSavings?) -> Bool { (s?.taxSavings ?? 0) > 0 }

    var body: some View {
        let showIRA = has(result.potentialSavingsIRA) && !iraMarkedNonDeductible
        if has(result.potentialSavings401k) || has(result.potentialSavingsMax401k) || showIRA {
            Card(title: "Ways to Lower Your Tax", systemImage: "chart.line.uptrend.xyaxis") {
                if let s = result.potentialSavings401k, has(s) {
                    Callout(tint: .green) {
                        Text("Increase 401(k) by \(formatMoney(s.additional401k))").fontWeight(.semibold).foregroundStyle(Color.positive)
                        Text("Save about \(formatMoney(s.taxSavings)) in taxes").font(.caption)
                    }
                }
                if let s = result.potentialSavingsMax401k, has(s) {
                    Callout(tint: .green) {
                        Text("Maximize Your 401(k)").fontWeight(.semibold).foregroundStyle(Color.positive)
                        Text("**Remaining space:** \(formatMoney(result.maxAdditional401k)) of \(formatMoney(result.retirementLimit))").font(.caption)
                        Text("**Current contribution:** \(formatMoney(result.retirementContributions))").font(.caption)
                        Text("Contributing the remaining \(formatMoney(result.maxAdditional401k)) could save about **\(formatMoney(s.taxSavings))** this year.").font(.caption)
                    }
                }
                if showIRA, let s = result.potentialSavingsIRA {
                    Callout(tint: .green) {
                        Text("Increase IRA by \(formatMoney(s.additionalIRA))").fontWeight(.semibold).foregroundStyle(Color.positive)
                        Text("Save about \(formatMoney(s.taxSavings)) in taxes").font(.caption)
                    }
                }
            }
        }
    }
}
