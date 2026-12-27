import SwiftUI
import TaxEngine

struct InputFormView: View {
    @Environment(CalculatorModel.self) private var model
    @Environment(KeypadController.self) private var keypad
    @State private var headerGone = false

    var body: some View {
        @Bindable var model = model
        let year = model.inputs.year
        let data = model.yearData

        ScrollViewReader { proxy in
        Form {
            Section {
                GlowSegmented(
                    title: "Tax Year",
                    options: getAvailableYears().map { (value: $0, label: String($0.rawValue)) },
                    selection: $model.inputs.year
                )
                .accessibilityIdentifier("taxYear")

                GlowMenuPicker(
                    title: "Filing Status",
                    options: FilingStatus.allCases.map { (value: $0, label: $0.displayName) },
                    selection: $model.inputs.filingStatus
                )
                .accessibilityIdentifier("filingStatus")

                GlowMenuPicker(
                    title: "State",
                    options: StateCode.allCases.map { (value: $0, label: $0 == .none ? "No State Tax" : $0.displayName) },
                    selection: $model.inputs.state
                )
                .accessibilityIdentifier("state")
                if model.inputs.state == .CA {
                    Toggle("I Rent My Home (Renter's Credit)", isOn: $model.inputs.isRenter)
                }

                CurrencyField(
                    title: "Annual Wages",
                    value: $model.inputs.grossIncome,
                    caption: model.isJoint ? "Pay from work for both of you, before deductions" : "Pay from work, before deductions",
                    accessibilityID: "grossIncome"
                )

                GlowMenuPicker(
                    title: "Age on Dec 31",
                    options: AgeGroup.allCases.map { (value: $0, label: $0.displayName) },
                    selection: $model.inputs.ageGroup
                )
                .accessibilityIdentifier("ageGroup")
            } header: {
                VStack(alignment: .leading, spacing: 28) {
                    GlowPageHeader(title: "Your Taxes", eyebrow: coverageLine(model.inputs), scrolledAway: $headerGone)
                    GlowSectionHeader("Basics")
                }
            } footer: {
                Text("Age 50+ raises the 401(k) and IRA limits, 55+ the HSA limit, and 60 to 63 gets a bigger 401(k) catch-up. 65+ adds an extra standard deduction\(model.inputs.filingStatus == .marriedSeparately ? "" : " and the \(formatMoney(data.seniorDeduction.amount)) senior deduction").")
            }
            .listRowBackground(Color.glowCell)
            .listRowSeparatorTint(Color.glowLine)

            if model.isJoint {
                Section {
                    CurrencyField(
                        title: "Spouse's Share of Wages",
                        value: $model.inputs.spouseWages,
                        caption: "Part of the wages your spouse earns",
                        accessibilityID: "spouseWages"
                    )
                    GlowMenuPicker(
                        title: "Spouse's Age on Dec 31",
                        options: AgeGroup.allCases.map { (value: $0, label: $0.displayName) },
                        selection: $model.inputs.spouseAgeGroup
                    )
                    .accessibilityIdentifier("spouseAgeGroup")
                } header: {
                    GlowSectionHeader("Spouse")
                } footer: {
                    Text("Your spouse's share only affects Social Security tax, which stops at a yearly wage cap for each worker. Leave it at $0 if one of you earns it all.")
                }
                .listRowBackground(Color.glowCell)
                .listRowSeparatorTint(Color.glowLine)
            }

            Section {
                CurrencyField(
                    title: "Pensions & IRA Withdrawals",
                    value: $model.inputs.pensionIncome,
                    caption: "Taxable amount, Form 1099-R",
                    accessibilityID: "pensionIncome"
                )
                CurrencyField(
                    title: "Social Security",
                    value: $model.inputs.socialSecurityBenefits,
                    caption: "Benefits for the year, Form SSA-1099 box 5",
                    accessibilityID: "socialSecurityBenefits"
                )
            } header: {
                GlowSectionHeader("Retirement Income")
            } footer: {
                Text(retirementIncomeFooter(model.inputs.filingStatus))
            }
            .listRowBackground(Color.glowCell)
            .listRowSeparatorTint(Color.glowLine)

            Section {
                CountStepper(title: "Children Under 17", value: $model.inputs.numChildren)
                    .accessibilityIdentifier("numChildren")
                CountStepper(title: "Other Dependents", value: $model.inputs.numOtherDependents)
                    .accessibilityIdentifier("numOtherDependents")
            } header: {
                GlowSectionHeader("Dependents")
            } footer: {
                Text("\(formatMoney(data.childTaxCredit)) per child, \(formatMoney(data.otherDependentCredit)) per other dependent.")
            }
            .listRowBackground(Color.glowCell)
            .listRowSeparatorTint(Color.glowLine)

            Section {
                let limits = model.limits
                let has401k = model.inputs.retirementContributions > 0
                let spouseHas401k = model.inputs.spouseRetirementContributions > 0
                // From 2026 a catch-up has to be Roth if last year's pay from the employer was over the line
                let rothThreshold = limits.rothCatchUpWageThreshold
                let catchUp = max(0, model.inputs.retirementContributions - data.retirementLimit.standard)
                let spouseCatchUp = max(0, model.inputs.spouseRetirementContributions - data.retirementLimit.standard)

                // Putting money in a 401(k) makes you covered by a workplace plan, so the switch locks on
                Toggle(isOn: Binding(
                    get: { model.inputs.isCoveredByPlan },
                    set: { model.inputs.isCoveredByEmployerPlan = $0 }
                )) {
                    ToggleLabel(title: "You're Covered by a Workplace Plan",
                                caption: has401k ? "Yes, because you put money in a 401(k)" : nil)
                }
                .disabled(has401k)
                .accessibilityIdentifier("coveredByPlan")
                // A separate return asks too: the spouse's plan sets your IRA deduction range
                if model.inputs.filingStatus == .marriedJointly || model.inputs.filingStatus == .marriedSeparately {
                    Toggle(isOn: Binding(
                        get: { model.inputs.isSpouseCoveredByPlan },
                        set: { model.inputs.isSpouseCoveredByEmployerPlan = $0 }
                    )) {
                        ToggleLabel(
                            title: "Spouse Is Covered by a Workplace Plan",
                            caption: spouseHas401k ? "Yes, because your spouse puts money in a 401(k)"
                                : model.isJoint ? nil : "Sets your IRA deduction limit on a separate return"
                        )
                    }
                    .disabled(spouseHas401k)
                    .accessibilityIdentifier("spouseCoveredByPlan")
                }
                VStack(spacing: 10) {
                    CurrencyField(
                        title: "401(k) / 403(b)",
                        value: $model.inputs.retirementContributions,
                        caption: model.hasOwnWages || model.result == nil
                            ? "\(String(year.rawValue)) limit \(formatMoney(limits.retirement))"
                            : "Only from your own wages",
                        accessibilityID: "retirementContributions",
                        limit: limits.retirement
                    )
                    // Only the pre-tax part lowers taxable income, so the bracket stop uses it
                    ContributionSlider(
                        title: "401(k) / 403(b)",
                        value: $model.inputs.retirementContributions,
                        limit: limits.retirement,
                        step: 100,
                        stops: model.bracketStops(
                            current: min(model.inputs.retirementContributions, limits.retirementPreTax),
                            limit: limits.retirementPreTax,
                            eligible: model.hasOwnWages
                        )
                    )
                }
                if let rothThreshold, catchUp > 0 {
                    Toggle(isOn: $model.inputs.isHighEarnerLastYear) {
                        ToggleLabel(
                            title: "Paid Over \(formatMoney(rothThreshold)) Last Year",
                            caption: model.inputs.isHighEarnerLastYear
                                ? "By this employer, so your \(formatMoney(catchUp)) catch-up goes in as Roth: taxed now, not deducted"
                                : "By this employer. If so, your catch-up has to go in as Roth, so it doesn't lower your tax."
                        )
                    }
                    .accessibilityIdentifier("highEarnerLastYear")
                }
                if model.isJoint && model.inputs.isSpouseCoveredByEmployerPlan {
                    VStack(spacing: 10) {
                        CurrencyField(
                            title: "Spouse 401(k) / 403(b)",
                            value: $model.inputs.spouseRetirementContributions,
                            caption: "Limit \(formatMoney(limits.spouseRetirement))",
                            accessibilityID: "spouseRetirementContributions",
                            limit: limits.spouseRetirement
                        )
                        ContributionSlider(
                            title: "Spouse 401(k) / 403(b)",
                            value: $model.inputs.spouseRetirementContributions,
                            limit: limits.spouseRetirement,
                            step: 100,
                            stops: model.bracketStops(
                                current: min(model.inputs.spouseRetirementContributions, limits.spouseRetirementPreTax),
                                limit: limits.spouseRetirementPreTax,
                                eligible: model.inputs.spouseWages > 0
                            )
                        )
                    }
                    if let rothThreshold, spouseCatchUp > 0 {
                        Toggle(isOn: $model.inputs.isSpouseHighEarnerLastYear) {
                            ToggleLabel(
                                title: "Spouse Paid Over \(formatMoney(rothThreshold)) Last Year",
                                caption: model.inputs.isSpouseHighEarnerLastYear
                                    ? "By their employer, so their \(formatMoney(spouseCatchUp)) catch-up goes in as Roth: taxed now, not deducted"
                                    : "By their employer. If so, their catch-up has to go in as Roth, so it doesn't lower your tax."
                            )
                        }
                        .accessibilityIdentifier("spouseHighEarnerLastYear")
                    }
                }
            } header: {
                GlowSectionHeader("Workplace Retirement")
            } footer: {
                let r = data.retirementLimit
                Text("\(String(year.rawValue)) 401(k) limit \(formatMoney(r.standard)), \(formatMoney(r.max)) at 50+, or \(formatMoney(r.standard + r.superCatchUp)) at 60 to 63. Workplace plan coverage affects whether Traditional IRA contributions are deductible, and putting money in a 401(k) counts as coverage.")
            }
            .listRowBackground(Color.glowCell)
            .listRowSeparatorTint(Color.glowLine)

            Section {
                VStack(spacing: 10) {
                    CurrencyField(
                        title: "Your Traditional IRA",
                        value: $model.inputs.iraContributions,
                        caption: model.hasCompensation || model.result == nil
                            ? "Limit \(formatMoney(model.limits.ira))"
                            : "Needs earned income (wages)",
                        accessibilityID: "iraContributions",
                        limit: model.limits.ira
                    )
                    ContributionSlider(
                        title: "Traditional IRA",
                        value: $model.inputs.iraContributions,
                        limit: model.limits.ira,
                        step: 50,
                        stops: model.bracketStops(
                            current: model.inputs.iraContributions, limit: model.limits.ira,
                            eligible: model.hasCompensation && !model.inputs.isNonDeductibleIRA
                                && (model.result?.iraDeductionInfo.isFullyDeductible ?? false)
                        )
                    )
                }
                if model.inputs.iraContributions > 0 {
                    Toggle("Non-Deductible (Backdoor Roth)", isOn: $model.inputs.isNonDeductibleIRA)
                }
                if model.isJoint {
                    VStack(spacing: 10) {
                        CurrencyField(
                            title: "Spouse Traditional IRA",
                            value: $model.inputs.spouseIraContributions,
                            caption: "Limit \(formatMoney(model.limits.spouseIra))",
                            accessibilityID: "spouseIraContributions",
                            limit: model.limits.spouseIra
                        )
                        ContributionSlider(
                            title: "Spouse Traditional IRA",
                            value: $model.inputs.spouseIraContributions,
                            limit: model.limits.spouseIra,
                            step: 50,
                            stops: model.bracketStops(
                                current: model.inputs.spouseIraContributions, limit: model.limits.spouseIra,
                                eligible: model.hasCompensation && !model.inputs.isSpouseNonDeductibleIRA
                                    && (model.result?.spouseIraDeductionInfo?.isFullyDeductible ?? false)
                            )
                        )
                    }
                    if model.inputs.spouseIraContributions > 0 {
                        Toggle("Spouse's IRA Is Non-Deductible", isOn: $model.inputs.isSpouseNonDeductibleIRA)
                    }
                }
            } header: {
                GlowSectionHeader("IRA")
            } footer: {
                if let info = model.result?.iraDeductionInfo, model.inputs.iraContributions > 0,
                   !model.inputs.isNonDeductibleIRA, info.isNonDeductible {
                    Text("At your income, this contribution isn't deductible. Consider marking it non-deductible or using a Roth IRA.")
                        .foregroundStyle(.orange)
                }
            }
            .listRowBackground(Color.glowCell)
            .listRowSeparatorTint(Color.glowLine)

            Section {
                GlowMenuPicker(
                    title: "HSA Coverage",
                    options: [(value: HSACoverageType.none, label: "No HSA"), (value: .selfOnly, label: "Self-Only"), (value: .family, label: "Family")],
                    selection: $model.inputs.hsaCoverageType
                )
                let limits = model.limits
                if model.inputs.hsaCoverageType != .none {
                    // The 55+ catch-up adds $1,000 per person 55 or older on the plan
                    let hsaBase = model.inputs.hsaCoverageType == .family ? data.hsaLimit.family : data.hsaLimit.selfOnly
                    VStack(spacing: 10) {
                        CurrencyField(
                            title: "HSA Contributions",
                            value: $model.inputs.hsaContributions,
                            caption: "Limit \(formatMoney(limits.hsa))\(limits.hsa > hsaBase ? ", with the 55+ catch-up" : "")",
                            accessibilityID: "hsaContributions",
                            limit: limits.hsa
                        )
                        ContributionSlider(
                            title: "HSA",
                            value: $model.inputs.hsaContributions,
                            limit: limits.hsa,
                            step: 50,
                            stops: model.bracketStops(current: model.inputs.hsaContributions, limit: limits.hsa)
                        )
                    }
                }
                CurrencyField(
                    title: "FSA Contributions",
                    value: $model.inputs.fsaContributions,
                    caption: "Limit \(formatMoney(limits.fsa))\(model.isJoint ? ", through your employer" : "")",
                    accessibilityID: "fsaContributions",
                    limit: limits.fsa
                )
                // Each spouse has their own health FSA limit, through their own employer
                if model.isJoint {
                    CurrencyField(
                        title: "Spouse FSA Contributions",
                        value: $model.inputs.spouseFsaContributions,
                        caption: "Limit \(formatMoney(limits.fsa)), through their employer",
                        accessibilityID: "spouseFsaContributions",
                        limit: limits.fsa
                    )
                }
                CurrencyField(
                    title: "Health Insurance Premiums",
                    value: $model.inputs.healthInsurancePremiums,
                    caption: "Pre-tax premiums paid through your employer",
                    accessibilityID: "healthInsurancePremiums"
                )
                if model.inputs.filingStatus != .marriedSeparately {
                    CurrencyField(
                        title: "Student Loan Interest",
                        value: $model.inputs.studentLoanInterest,
                        caption: "Deduction up to \(formatMoney(data.studentLoanInterestLimit)), phased out at higher incomes",
                        accessibilityID: "studentLoanInterest"
                    )
                }
                CurrencyField(
                    title: "Educator Expenses",
                    value: $model.inputs.educatorExpenses,
                    caption: "Up to \(formatMoney(limits.educator)) for K–12 teachers",
                    accessibilityID: "educatorExpenses",
                    limit: limits.educator
                )
                if model.isJoint {
                    CurrencyField(
                        title: "Spouse Educator Expenses",
                        value: $model.inputs.spouseEducatorExpenses,
                        caption: "Up to \(formatMoney(limits.educator)) if your spouse teaches K–12 too",
                        accessibilityID: "spouseEducatorExpenses",
                        limit: limits.educator
                    )
                }
            } header: {
                GlowSectionHeader("Health & Other Deductions")
            }
            .listRowBackground(Color.glowCell)
            .listRowSeparatorTint(Color.glowLine)

            Section {
                let separate = model.inputs.filingStatus == .marriedSeparately
                CurrencyField(
                    title: "Tips",
                    value: $model.inputs.qualifiedTips,
                    caption: separate ? "Not deductible when married filing separately" : "From a tipped job, included in income above. Up to $25,000",
                    accessibilityID: "qualifiedTips"
                )
                CurrencyField(
                    title: "Overtime premium",
                    value: $model.inputs.qualifiedOvertime,
                    caption: separate ? "Not deductible when married filing separately"
                        : "Just the extra half of time-and-a-half. Up to \(formatMoney(model.isJoint ? data.overtimeDeduction.max.joint : data.overtimeDeduction.max.other))",
                    accessibilityID: "qualifiedOvertime"
                )
                CurrencyField(
                    title: "Car loan interest",
                    value: $model.inputs.carLoanInterest,
                    caption: "New, US-assembled vehicle, loan after 2024. Up to $10,000",
                    accessibilityID: "carLoanInterest"
                )
                CurrencyField(
                    title: "Cash donations to charity",
                    value: $model.inputs.charitableDonations,
                    caption: data.charitableDeduction.other > 0
                        ? "Up to \(formatMoney(model.isJoint ? data.charitableDeduction.joint : data.charitableDeduction.other)) without itemizing"
                        : "Starts in 2026",
                    accessibilityID: "charitableDonations"
                )
            } header: {
                GlowSectionHeader("Tips, Overtime & Car Loan")
            } footer: {
                Text("Federal deductions for 2025–2028 that phase out at higher incomes\(model.inputs.state == .CA ? ". California doesn't allow them." : ".")")
            }
            .listRowBackground(Color.glowCell)
            .listRowSeparatorTint(Color.glowLine)

            Section {
                Button("Reset All Fields", role: .destructive) { keypad.dismiss(); model.reset() }
                    .foregroundStyle(Color.negative)
            } footer: {
                Text("Your entries are saved only on this iPhone. Estimates federal\(model.inputs.state == .CA ? " and California" : "") income tax and payroll tax, using IRS\(model.inputs.state == .CA ? " and FTB" : "") figures for \(String(year.rawValue)). Not tax advice.")
            }
            .listRowBackground(Color.glowCell)
            .listRowSeparatorTint(Color.glowLine)
        }
        .toggleStyle(GlowToggleStyle())
        // Glowline ground behind the form; rows sit on dark glass cells with hairlines
        .scrollContentBackground(.hidden)
        .background(Color.glowGround)
        .glowPageChrome("Your Taxes", showTitle: headerGone)
        // Keep the field being edited in view above the keypad
        .onChange(of: keypad.activeID) { _, id in
            guard let id else { return }
            withAnimation(.easeOut(duration: 0.3)) { proxy.scrollTo(id, anchor: .center) }
        }
        }
    }
}

/// What counts as retirement income and how it's taxed
private func retirementIncomeFooter(_ status: FilingStatus) -> String {
    var text = "Include pensions, annuities and traditional IRA or 401(k) withdrawals (RMDs too), not qualified Roth withdrawals. None of it owes payroll tax or SDI. Up to 85% of Social Security is taxed federally, depending on your other income, and California doesn't tax it. A 10% penalty on withdrawals before 59½ isn't included."
    if status == .marriedJointly { text += " Enter both of you together." }
    if status == .marriedSeparately {
        text += " On a separate return this assumes you lived with your spouse at some point in the year. If you lived apart all year, less of it is taxed."
    }
    return text
}
