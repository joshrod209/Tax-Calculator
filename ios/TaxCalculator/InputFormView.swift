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

                CurrencyField(title: "Gross Annual Income", value: $model.inputs.grossIncome, accessibilityID: "grossIncome")

                Toggle("Age 50 or Older", isOn: $model.inputs.isAge50Plus)
                Toggle("Age 65 or Older", isOn: $model.inputs.isAge65Plus)
            } header: {
                VStack(alignment: .leading, spacing: 28) {
                    GlowPageHeader(title: "Your Taxes", eyebrow: coverageLine(model.inputs), scrolledAway: $headerGone)
                    GlowSectionHeader("Basics")
                }
            }
            .listRowBackground(Color.glowCell)
            .listRowSeparatorTint(Color.glowLine)

            if model.isJoint {
                Section {
                    CurrencyField(
                        title: "Spouse's Share of Income",
                        value: $model.inputs.spouseWages,
                        caption: "Part of the gross income your spouse earns",
                        accessibilityID: "spouseWages"
                    )
                    Toggle("Spouse Is 50 or Older", isOn: $model.inputs.isSpouseAge50Plus)
                    Toggle("Spouse Is 65 or Older", isOn: $model.inputs.isSpouseAge65Plus)
                } header: {
                    GlowSectionHeader("Spouse")
                } footer: {
                    Text("Only affects Social Security tax, which stops at a yearly wage cap for each worker. Leave at $0 if one of you earns it all.")
                }
                .listRowBackground(Color.glowCell)
                .listRowSeparatorTint(Color.glowLine)
            }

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
                Toggle("You're Covered by a Workplace Plan", isOn: $model.inputs.isCoveredByEmployerPlan)
                if model.isJoint {
                    Toggle("Spouse Is Covered by a Workplace Plan", isOn: $model.inputs.isSpouseCoveredByEmployerPlan)
                }
                VStack(spacing: 10) {
                    CurrencyField(
                        title: "401(k) / 403(b)",
                        value: $model.inputs.retirementContributions,
                        caption: "\(String(year.rawValue)) limit \(formatMoney(model.retirementLimit))",
                        accessibilityID: "retirementContributions",
                        limit: model.retirementLimit
                    )
                    ContributionSlider(
                        title: "401(k) / 403(b)",
                        value: $model.inputs.retirementContributions,
                        limit: model.retirementLimit,
                        step: 100,
                        stops: model.bracketStops(current: model.inputs.retirementContributions, limit: model.retirementLimit)
                    )
                }
                if model.isJoint && model.inputs.isSpouseCoveredByEmployerPlan {
                    VStack(spacing: 10) {
                        CurrencyField(
                            title: "Spouse 401(k) / 403(b)",
                            value: $model.inputs.spouseRetirementContributions,
                            caption: "Limit \(formatMoney(model.spouseRetirementLimit))",
                            accessibilityID: "spouseRetirementContributions",
                            limit: model.spouseRetirementLimit
                        )
                        ContributionSlider(
                            title: "Spouse 401(k) / 403(b)",
                            value: $model.inputs.spouseRetirementContributions,
                            limit: model.spouseRetirementLimit,
                            step: 100,
                            stops: model.bracketStops(current: model.inputs.spouseRetirementContributions, limit: model.spouseRetirementLimit)
                        )
                    }
                }
            } header: {
                GlowSectionHeader("Workplace Retirement")
            } footer: {
                Text("Workplace plan coverage affects whether Traditional IRA contributions are deductible.")
            }
            .listRowBackground(Color.glowCell)
            .listRowSeparatorTint(Color.glowLine)

            Section {
                VStack(spacing: 10) {
                    CurrencyField(
                        title: "Your Traditional IRA",
                        value: $model.inputs.iraContributions,
                        caption: "Limit \(formatMoney(model.iraLimit))",
                        accessibilityID: "iraContributions",
                        limit: model.iraLimit
                    )
                    ContributionSlider(
                        title: "Traditional IRA",
                        value: $model.inputs.iraContributions,
                        limit: model.iraLimit,
                        step: 50,
                        stops: model.bracketStops(
                            current: model.inputs.iraContributions, limit: model.iraLimit,
                            eligible: !model.inputs.isNonDeductibleIRA && (model.result?.iraDeductionInfo.isFullyDeductible ?? false)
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
                            caption: "Limit \(formatMoney(model.spouseIRALimit))",
                            accessibilityID: "spouseIraContributions",
                            limit: model.spouseIRALimit
                        )
                        ContributionSlider(
                            title: "Spouse Traditional IRA",
                            value: $model.inputs.spouseIraContributions,
                            limit: model.spouseIRALimit,
                            step: 50,
                            stops: model.bracketStops(
                                current: model.inputs.spouseIraContributions, limit: model.spouseIRALimit,
                                eligible: !model.inputs.isSpouseNonDeductibleIRA && (model.result?.spouseIraDeductionInfo?.isFullyDeductible ?? false)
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
                if model.inputs.hsaCoverageType != .none {
                    VStack(spacing: 10) {
                        CurrencyField(
                            title: "HSA Contributions",
                            value: $model.inputs.hsaContributions,
                            caption: "Limit \(formatMoney(model.hsaLimit))",
                            accessibilityID: "hsaContributions",
                            limit: model.hsaLimit
                        )
                        ContributionSlider(
                            title: "HSA",
                            value: $model.inputs.hsaContributions,
                            limit: model.hsaLimit,
                            step: 50,
                            stops: model.bracketStops(current: model.inputs.hsaContributions, limit: model.hsaLimit)
                        )
                    }
                }
                CurrencyField(
                    title: "FSA Contributions",
                    value: $model.inputs.fsaContributions,
                    caption: "Limit \(formatMoney(data.fsaLimit))",
                    accessibilityID: "fsaContributions",
                    limit: data.fsaLimit
                )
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
                    caption: "Up to \(formatMoney(data.educatorExpensesLimit)) for K–12 teachers",
                    accessibilityID: "educatorExpenses",
                    limit: data.educatorExpensesLimit
                )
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
                Text("Estimates federal\(model.inputs.state == .CA ? " and California" : "") income tax and payroll tax, using IRS\(model.inputs.state == .CA ? " and FTB" : "") figures for \(String(year.rawValue)). Not tax advice.")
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
