// Port of lib/tax-calculations.ts (plus the IRA recommendation step from hooks/useTaxCalculator.ts)
import Foundation

public struct TaxInputs: Codable, Sendable, Equatable {
    public var year: TaxYear = .y2026
    public var filingStatus: FilingStatus = .single
    /// Total wages for the return (both spouses on a joint return)
    public var grossIncome: Double = 0
    /// Joint returns: the part of grossIncome your spouse earns (each worker has their own Social Security wage base)
    public var spouseWages: Double = 0
    /// Taxable pensions, annuities and traditional IRA/401(k) withdrawals (both spouses on a joint
    /// return). Taxed as income, but not wages: no payroll tax or SDI, and not compensation for an
    /// IRA or earned income for the child credit.
    public var pensionIncome: Double = 0
    /// Social Security benefits for the year, SSA-1099 box 5 (both spouses on a joint return)
    public var socialSecurityBenefits: Double = 0
    /// Age on December 31 of the tax year
    public var ageGroup: AgeGroup = .under50
    /// Spouse's age on December 31; joint returns only
    public var spouseAgeGroup: AgeGroup = .under50
    /// Qualifying children under 17 (Child Tax Credit)
    public var numChildren = 0
    /// Other dependents (Credit for Other Dependents)
    public var numOtherDependents = 0
    /// 401(k)/403(b) deferrals, pre-tax unless a catch-up has to be Roth (see isHighEarnerLastYear)
    public var retirementContributions: Double = 0
    /// Spouse's 401(k)/403(b); joint returns only
    public var spouseRetirementContributions: Double = 0
    /// Pay from this employer last year was over the Roth catch-up threshold ($150,000 for
    /// 2026), so any 401(k) catch-up has to go in as Roth and doesn't lower taxable income
    public var isHighEarnerLastYear = false
    public var isSpouseHighEarnerLastYear = false
    public var iraContributions: Double = 0
    public var spouseIraContributions: Double = 0
    /// Traditional IRA contribution marked non-deductible (e.g. backdoor Roth)
    public var isNonDeductibleIRA = false
    public var isSpouseNonDeductibleIRA = false
    public var hsaCoverageType: HSACoverageType = .none
    public var hsaContributions: Double = 0
    public var healthInsurancePremiums: Double = 0
    /// Health FSA through your employer
    public var fsaContributions: Double = 0
    /// Spouse's health FSA through their own employer (each has their own limit); joint returns only
    public var spouseFsaContributions: Double = 0
    public var studentLoanInterest: Double = 0
    public var educatorExpenses: Double = 0
    /// Spouse's own educator expenses ($300 limit each); joint returns only
    public var spouseEducatorExpenses: Double = 0
    /// The workplace plan switch. Making 401(k) deferrals counts as coverage either way (see isCoveredByPlan).
    public var isCoveredByEmployerPlan = false
    public var isSpouseCoveredByEmployerPlan = false
    /// Tips from a tipped occupation, already included in grossIncome
    public var qualifiedTips: Double = 0
    /// The extra "half" of time-and-a-half overtime pay, already included in grossIncome
    public var qualifiedOvertime: Double = 0
    /// Interest on a loan for a new, US-assembled personal vehicle taken out after 2024
    public var carLoanInterest: Double = 0
    /// Cash gifts to charity (deductible without itemizing from 2026)
    public var charitableDonations: Double = 0
    public var state: StateCode = .none
    /// Rents their home in the state (California renter's credit)
    public var isRenter = false

    public init() {}

    private enum CodingKeys: String, CodingKey {
        case year, filingStatus, grossIncome, spouseWages, pensionIncome, socialSecurityBenefits, ageGroup, spouseAgeGroup,
             numChildren, numOtherDependents, retirementContributions, spouseRetirementContributions,
             isHighEarnerLastYear, isSpouseHighEarnerLastYear,
             iraContributions, spouseIraContributions, isNonDeductibleIRA, isSpouseNonDeductibleIRA,
             hsaCoverageType, hsaContributions, healthInsurancePremiums, fsaContributions, spouseFsaContributions,
             studentLoanInterest, educatorExpenses, spouseEducatorExpenses,
             isCoveredByEmployerPlan, isSpouseCoveredByEmployerPlan,
             qualifiedTips, qualifiedOvertime, carLoanInterest, charitableDonations, state, isRenter
    }

    /// Any field left out keeps its default ($0 / false / 2026 single), as the shared fixtures expect.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func v<T: Decodable>(_ key: CodingKeys, _ current: T) throws -> T {
            try c.decodeIfPresent(T.self, forKey: key) ?? current
        }
        year = try v(.year, year)
        filingStatus = try v(.filingStatus, filingStatus)
        grossIncome = try v(.grossIncome, grossIncome)
        spouseWages = try v(.spouseWages, spouseWages)
        pensionIncome = try v(.pensionIncome, pensionIncome)
        socialSecurityBenefits = try v(.socialSecurityBenefits, socialSecurityBenefits)
        ageGroup = try v(.ageGroup, ageGroup)
        spouseAgeGroup = try v(.spouseAgeGroup, spouseAgeGroup)
        numChildren = try v(.numChildren, numChildren)
        numOtherDependents = try v(.numOtherDependents, numOtherDependents)
        retirementContributions = try v(.retirementContributions, retirementContributions)
        spouseRetirementContributions = try v(.spouseRetirementContributions, spouseRetirementContributions)
        isHighEarnerLastYear = try v(.isHighEarnerLastYear, isHighEarnerLastYear)
        isSpouseHighEarnerLastYear = try v(.isSpouseHighEarnerLastYear, isSpouseHighEarnerLastYear)
        iraContributions = try v(.iraContributions, iraContributions)
        spouseIraContributions = try v(.spouseIraContributions, spouseIraContributions)
        isNonDeductibleIRA = try v(.isNonDeductibleIRA, isNonDeductibleIRA)
        isSpouseNonDeductibleIRA = try v(.isSpouseNonDeductibleIRA, isSpouseNonDeductibleIRA)
        hsaCoverageType = try v(.hsaCoverageType, hsaCoverageType)
        hsaContributions = try v(.hsaContributions, hsaContributions)
        healthInsurancePremiums = try v(.healthInsurancePremiums, healthInsurancePremiums)
        fsaContributions = try v(.fsaContributions, fsaContributions)
        spouseFsaContributions = try v(.spouseFsaContributions, spouseFsaContributions)
        studentLoanInterest = try v(.studentLoanInterest, studentLoanInterest)
        educatorExpenses = try v(.educatorExpenses, educatorExpenses)
        spouseEducatorExpenses = try v(.spouseEducatorExpenses, spouseEducatorExpenses)
        isCoveredByEmployerPlan = try v(.isCoveredByEmployerPlan, isCoveredByEmployerPlan)
        isSpouseCoveredByEmployerPlan = try v(.isSpouseCoveredByEmployerPlan, isSpouseCoveredByEmployerPlan)
        qualifiedTips = try v(.qualifiedTips, qualifiedTips)
        qualifiedOvertime = try v(.qualifiedOvertime, qualifiedOvertime)
        carLoanInterest = try v(.carLoanInterest, carLoanInterest)
        charitableDonations = try v(.charitableDonations, charitableDonations)
        state = try v(.state, state)
        isRenter = try v(.isRenter, isRenter)
    }
}

public struct PotentialSavings: Codable, Sendable, Equatable {
    public let additional401k: Double
    public let additionalIRA: Double
    public let totalAdditional: Double
    public let taxSavings: Double
    public let marginalRate: Double
    public let newMarginalRate: Double
    public let currentTaxableIncome: Double
    public let newTaxableIncome: Double
}

struct TaxCore {
    var magi: Double
    var agi: Double
    var taxableSocialSecurity: Double
    var iraDeduction: Double
    var iraDeductionInfo: IRADeductionInfo
    var spouseIraDeductionInfo: IRADeductionInfo?
    var studentLoanDeduction: Double
    var standardDeduction: Double
    var seniorDeduction: Double
    var tipsDeduction: Double
    var overtimeDeduction: Double
    var carLoanInterestDeduction: Double
    var charitableDeduction: Double
    var taxableIncome: Double
    var taxBeforeCredits: Double
    var dependentCredit: Double
    var taxObligation: Double
    var refundableChildCredit: Double
    var netIncomeTax: Double
    var marginalRate: Double
    var bracket: TaxBracket
}

public struct TaxCalculationResult: Codable, Sendable, Equatable {
    public let magi: Double
    public let agi: Double
    /// The part of Social Security benefits in AGI (up to 85%)
    public let taxableSocialSecurity: Double
    /// Traditional IRA deduction actually taken (you + spouse)
    public let iraDeduction: Double
    public let iraDeductionInfo: IRADeductionInfo
    public let spouseIraDeductionInfo: IRADeductionInfo?
    public let studentLoanDeduction: Double
    public let standardDeduction: Double
    public let seniorDeduction: Double
    public let tipsDeduction: Double
    public let overtimeDeduction: Double
    public let carLoanInterestDeduction: Double
    public let charitableDeduction: Double
    public let taxableIncome: Double
    public let taxBeforeCredits: Double
    /// Non-refundable Child Tax Credit + Credit for Other Dependents actually used
    public let dependentCredit: Double
    /// Income tax after non-refundable credits (never below zero)
    public let taxObligation: Double
    /// Refundable part of the Child Tax Credit (Additional Child Tax Credit)
    public let refundableChildCredit: Double
    /// taxObligation minus refundable credits; negative means a refund
    public let netIncomeTax: Double
    public let marginalRate: Double

    /// Wages
    public let grossIncome: Double
    public let pensionIncome: Double
    public let socialSecurityBenefits: Double
    /// Wages, pensions and all Social Security benefits, taxable or not
    public let totalIncome: Double
    public let retirementContributions: Double
    public let spouseRetirementContributions: Double
    public let iraContributions: Double
    public let spouseIraContributions: Double
    public let hsaContributions: Double
    public let healthInsurancePremiums: Double
    public let fsaContributions: Double
    public let studentLoanInterest: Double
    public let educatorExpenses: Double
    /// Above-the-line deductions actually allowed (pre-tax 401(k), deductible IRA amounts, phased student loan interest)
    public let totalDeductions: Double
    /// 401(k) catch-up that has to go in as Roth: in totalContributions, not in totalDeductions
    public let rothCatchUpContributions: Double
    /// Cash set aside from pay: retirement, IRA, HSA, premiums, FSA
    public let totalContributions: Double
    /// Income tax rate after all credits, as % of total income
    public let effectiveRate: Double
    /// Wages subject to payroll tax: gross minus cafeteria-plan items (HSA, premiums, FSA); 401(k) is still taxed
    public let payrollWages: Double
    public let socialSecurityTax: Double
    /// Medicare including the 0.9% Additional Medicare Tax
    public let medicareTax: Double
    public let payrollTax: Double
    /// State income tax details, or nil when no state is selected
    public let stateTax: StateTaxResult?
    public let stateIncomeTax: Double
    /// State payroll tax withheld from wages (California SDI)
    public let statePayrollTax: Double
    /// Total income − federal and state income tax − payroll taxes − money set aside (retirement, IRA, HSA, premiums, FSA)
    public let takeHomePay: Double
    public let bracketInfo: BracketInfo
    public let year: TaxYear
    public let potentialSavings401k: PotentialSavings?
    public let potentialSavingsIRA: PotentialSavings?
    public let potentialSavingsMax401k: PotentialSavings?
    public let potentialSavingsMaxIRA: PotentialSavings?
    public let maxAdditional401k: Double
    public let maxAdditionalIRA: Double
    public let maxAdditionalSpouseIRA: Double
    public let retirementLimit: Double
    public let iraLimit: Double
}

/// Linear phase-out: 1 below start, 0 at or above end
private func phaseOutFraction(_ income: Double, _ start: Double, _ end: Double) -> Double {
    if income <= start { return 1 }
    if income >= end { return 0 }
    return (end - income) / (end - start)
}

/// The part of Social Security benefits that's taxable (IRC §86, the Form 1040 Social Security
/// Benefits Worksheet). `otherIncome` is income other than the benefits less adjustments, not
/// counting the student loan interest deduction. Up to 50% of benefits is taxed once half the
/// benefits plus other income passes $25,000 ($32,000 joint), and up to 85% past $34,000 ($44,000
/// joint). These amounts aren't indexed. Married filing separately assumes the couple lived
/// together at some point in the year, which leaves no base amount.
public func taxableSocialSecurity(_ benefits: Double, otherIncome: Double, filingStatus: FilingStatus) -> Double {
    if benefits <= 0 { return 0 }
    let separate = filingStatus == .marriedSeparately
    let isJoint = filingStatus == .marriedJointly
    let base: Double = separate ? 0 : isJoint ? 32000 : 25000
    let tier: Double = separate ? 0 : isJoint ? 12000 : 9000
    let half = benefits / 2
    let over = max(0, half + otherIncome - base)
    let atHalf = min(half, min(over, tier) / 2)
    return min(atHalf + 0.85 * max(0, over - tier), 0.85 * benefits)
}

func computeTax(_ inputs: TaxInputs) -> TaxCore {
    let status = inputs.filingStatus
    let year = inputs.year
    let data = getTaxYearData(year)
    let isJoint = status == .marriedJointly
    let you = inputs.ageGroup
    let spouse = inputs.spouseAgeGroup
    // Catch-ups that have to be Roth don't lower taxable income
    let retirement = retirementSplit(inputs)
    let educatorExpenses = totalEducatorExpenses(inputs)
    let benefits = inputs.socialSecurityBenefits

    // Wages after pre-tax payroll deductions: the compensation IRA contributions are limited to,
    // and the earned income for the refundable child credit. Pensions are neither.
    let wages = taxableWages(inputs, retirement)
    // Income other than Social Security, before the IRA and student loan deductions
    let incomeBeforeBenefits = wages + inputs.pensionIncome - educatorExpenses

    // MAGI for IRA deductibility / Roth: before the IRA and student loan deductions, with Social
    // Security taxed as if there were no IRA deduction (Pub 590-A, Appendix B)
    let magi = max(0, incomeBeforeBenefits +
        taxableSocialSecurity(benefits, otherIncome: incomeBeforeBenefits, filingStatus: status))

    // IRA contributions are limited to taxable compensation; on a joint return the couple shares it
    let compensation = wages
    let yourIraBasis = min(inputs.iraContributions, compensation)
    let spouseIraBasis = min(inputs.spouseIraContributions, max(0, compensation - inputs.iraContributions))

    // 401(k) deferrals count as workplace plan coverage even with the switch off
    let youCovered = inputs.isCoveredByPlan
    let spouseCovered = inputs.isSpouseCoveredByPlan
    let iraDeductionInfo = calculateTraditionalIRADeductible(
        magi: magi,
        filingStatus: status,
        isCoveredByEmployerPlan: youCovered,
        isSpouseCoveredByEmployerPlan: spouseCovered,
        iraContribution: yourIraBasis,
        year: year,
        isEligibleForCatchUp: you.isAge50Plus
    )

    var spouseIraDeductionInfo: IRADeductionInfo?
    if isJoint && inputs.spouseIraContributions > 0 {
        spouseIraDeductionInfo = calculateTraditionalIRADeductible(
            magi: magi,
            filingStatus: status,
            isCoveredByEmployerPlan: spouseCovered,
            isSpouseCoveredByEmployerPlan: youCovered,
            iraContribution: spouseIraBasis,
            year: year,
            isEligibleForCatchUp: spouse.isAge50Plus
        )
    }
    // A contribution marked non-deductible is never deducted, whatever the limits allow
    let yourIraDeduction = inputs.isNonDeductibleIRA ? 0 : iraDeductionInfo.deductibleAmount
    let spouseIraDeduction = inputs.isSpouseNonDeductibleIRA ? 0 : (spouseIraDeductionInfo?.deductibleAmount ?? 0)
    let iraDeduction = yourIraDeduction + spouseIraDeduction

    // The IRA deduction lowers the income that decides how much Social Security is taxed; the
    // student loan deduction doesn't (worksheet line 6)
    let taxableBenefits = taxableSocialSecurity(benefits, otherIncome: incomeBeforeBenefits - iraDeduction,
                                                filingStatus: status)
    let agiBeforeStudentLoan = incomeBeforeBenefits + taxableBenefits - iraDeduction

    // Student loan interest: capped, phased out on AGI before this deduction, not allowed for MFS
    var studentLoanDeduction = 0.0
    if status != .marriedSeparately && inputs.studentLoanInterest > 0 {
        let range = isJoint ? data.studentLoanPhaseOut.joint : data.studentLoanPhaseOut.other
        let capped = min(inputs.studentLoanInterest, data.studentLoanInterestLimit)
        let fraction = phaseOutFraction(agiBeforeStudentLoan, range.phaseOutStart, range.phaseOutEnd)
        studentLoanDeduction = (capped * fraction * 100).rounded() / 100
    }

    let agi = max(0, agiBeforeStudentLoan - studentLoanDeduction)

    let standardDeduction = calculateStandardDeduction(
        filingStatus: status,
        isAge65Plus: you.isAge65Plus,
        year: year,
        isSpouseAge65Plus: spouse.isAge65Plus
    )

    // Senior deduction: $6,000 per qualifying person, each reduced by 6% of MAGI over
    // the threshold. Married couples must file jointly to claim it.
    var seniorDeduction = 0.0
    if status != .marriedSeparately {
        let qualifying = (you.isAge65Plus ? 1.0 : 0) + (isJoint && spouse.isAge65Plus ? 1.0 : 0)
        let senior = data.seniorDeduction
        let threshold = isJoint ? senior.joint : senior.other
        let perPerson = max(0, senior.amount - senior.phaseOutRate * max(0, agi - threshold))
        seniorDeduction = qualifying * perPerson
    }

    // Schedule 1-A deductions for tips, overtime and car loan interest; MAGI here is AGI
    func overBy(_ threshold: TaxYearData.JointOther<Double>) -> Double { max(0, agi - (isJoint ? threshold.joint : threshold.other)) / 1000 }
    func cap(_ amount: Double, _ d: TaxYearData.PhasedDeduction) -> Double {
        min(max(0, amount), isJoint ? d.max.joint : d.max.other)
    }
    var tipsDeduction = 0.0
    var overtimeDeduction = 0.0
    if status != .marriedSeparately {
        let tips = data.tipsDeduction
        tipsDeduction = max(0, cap(inputs.qualifiedTips, tips) - tips.reductionPer1000 * overBy(tips.threshold).rounded(.down))
        let ot = data.overtimeDeduction
        overtimeDeduction = max(0, cap(inputs.qualifiedOvertime, ot) - ot.reductionPer1000 * overBy(ot.threshold).rounded(.down))
    }
    let car = data.carLoanInterestDeduction
    let carLoanInterestDeduction = max(0, cap(inputs.carLoanInterest, car) - car.reductionPer1000 * overBy(car.threshold).rounded(.up))
    let charitableDeduction = min(
        max(0, inputs.charitableDonations),
        isJoint ? data.charitableDeduction.joint : data.charitableDeduction.other
    )

    let taxableIncome = max(0, agi - standardDeduction - seniorDeduction - tipsDeduction -
        overtimeDeduction - carLoanInterestDeduction - charitableDeduction)
    let bracket = findTaxBracket(taxableIncome: taxableIncome, filingStatus: status, year: year)
    let taxBeforeCredits = max(0, bracket.tax(on: taxableIncome))

    // Child Tax Credit + Credit for Other Dependents, reduced by $50 per $1,000 (or fraction)
    // over the threshold. Only the non-refundable part is modeled.
    let creditThreshold = isJoint ? data.childCreditPhaseOut.joint : data.childCreditPhaseOut.other
    let grossCredit =
        Double(max(0, inputs.numChildren)) * data.childTaxCredit +
        Double(max(0, inputs.numOtherDependents)) * data.otherDependentCredit
    let creditReduction = 50 * (max(0, agi - creditThreshold) / 1000).rounded(.up)
    let allowedCredit = max(0, grossCredit - creditReduction)
    let dependentCredit = min(allowedCredit, taxBeforeCredits)

    // Refundable part (Schedule 8812): the unused credit, capped per child and at 15% of
    // earned income over $2,500. Earned income is taxable wages (pay after 401(k) and
    // cafeteria-plan deductions). The 3+ children alternative needs the Earned Income
    // Credit, which isn't modeled, so only the 15% method is used.
    let refundable = data.refundableChildCredit
    let earnedIncome = wages
    let refundableChildCredit = max(0, min(
        allowedCredit - dependentCredit,
        Double(max(0, inputs.numChildren)) * refundable.maxPerChild,
        refundable.rate * max(0, earnedIncome - refundable.earnedIncomeThreshold)
    ))
    let taxObligation = taxBeforeCredits - dependentCredit

    return TaxCore(
        magi: magi,
        agi: agi,
        taxableSocialSecurity: taxableBenefits,
        iraDeduction: iraDeduction,
        iraDeductionInfo: iraDeductionInfo,
        spouseIraDeductionInfo: spouseIraDeductionInfo,
        studentLoanDeduction: studentLoanDeduction,
        standardDeduction: standardDeduction,
        seniorDeduction: seniorDeduction,
        tipsDeduction: tipsDeduction,
        overtimeDeduction: overtimeDeduction,
        carLoanInterestDeduction: carLoanInterestDeduction,
        charitableDeduction: charitableDeduction,
        taxableIncome: taxableIncome,
        taxBeforeCredits: taxBeforeCredits,
        dependentCredit: dependentCredit,
        taxObligation: taxObligation,
        refundableChildCredit: refundableChildCredit,
        netIncomeTax: taxObligation - refundableChildCredit,
        marginalRate: bracket.rate * 100,
        bracket: bracket
    )
}

public struct PayrollTax: Codable, Sendable, Equatable {
    public let payrollWages: Double
    public let socialSecurityTax: Double
    public let medicareTax: Double
    public let payrollTax: Double
}

/// Employee share of Social Security and Medicare on wages. Cafeteria-plan items (HSA through
/// payroll, health premiums, health FSA) are exempt; 401(k) deferrals are not. On a joint return
/// the Social Security wage base applies to each spouse's wages, and Additional Medicare Tax to
/// their combined wages.
public func calculatePayrollTax(_ inputs: TaxInputs) -> PayrollTax {
    let p = getTaxYearData(inputs.year).payroll
    let isJoint = inputs.filingStatus == .marriedJointly
    let spouseFsa = isJoint ? inputs.spouseFsaContributions : 0
    let exempt = inputs.hsaContributions + inputs.healthInsurancePremiums + inputs.fsaContributions + spouseFsa
    let payrollWages = max(0, inputs.grossIncome - exempt)
    // The spouse's own FSA comes out of the spouse's pay
    let spouseWages = isJoint ? min(max(0, inputs.spouseWages - spouseFsa), payrollWages) : 0
    let yourWages = payrollWages - spouseWages

    let socialSecurityTax =
        p.socialSecurityRate * (min(yourWages, p.socialSecurityWageBase) + min(spouseWages, p.socialSecurityWageBase))
    let threshold = p.additionalMedicareThreshold[inputs.filingStatus]
    let medicareTax =
        p.medicareRate * payrollWages + p.additionalMedicareRate * max(0, payrollWages - threshold)

    return PayrollTax(payrollWages: payrollWages, socialSecurityTax: socialSecurityTax,
                      medicareTax: medicareTax, payrollTax: socialSecurityTax + medicareTax)
}

/// Health FSA on the return: yours, plus your spouse's on a joint return
private func totalFsa(_ inputs: TaxInputs) -> Double {
    inputs.fsaContributions + (inputs.filingStatus == .marriedJointly ? inputs.spouseFsaContributions : 0)
}

/// Educator expenses on the return: yours, plus your spouse's on a joint return
private func totalEducatorExpenses(_ inputs: TaxInputs) -> Double {
    inputs.educatorExpenses + (inputs.filingStatus == .marriedJointly ? inputs.spouseEducatorExpenses : 0)
}

/// Wages less pre-tax 401(k) and cafeteria-plan items (W-2 box 1). Same subtraction order as the TS version.
private func taxableWages(_ inputs: TaxInputs, _ retirement: RetirementSplit) -> Double {
    max(0, inputs.grossIncome - (retirement.preTax + retirement.spousePreTax) - inputs.hsaContributions -
        inputs.healthInsurancePremiums - totalFsa(inputs))
}

/// Federal plus state income tax for a set of inputs
private func totalIncomeTax(_ inputs: TaxInputs, _ core: TaxCore) -> Double {
    let state = calculateStateTax(inputs, federalAgi: core.agi, payrollWages: calculatePayrollTax(inputs).payrollWages,
                                  taxableSocialSecurity: core.taxableSocialSecurity)
    return core.netIncomeTax + (state?.incomeTax ?? 0)
}

/// Tax saved by adding pre-tax contributions, found by recomputing the whole return
/// (federal and state) so IRA deductibility, phase-outs and credits are all reflected.
public func estimateTaxSavings(
    _ inputs: TaxInputs,
    additional401k: Double,
    additionalIRA: Double,
    additionalSpouseIRA: Double = 0
) -> PotentialSavings {
    let base = computeTax(inputs)
    var changedInputs = inputs
    changedInputs.retirementContributions += additional401k
    changedInputs.iraContributions += additionalIRA
    changedInputs.spouseIraContributions += additionalSpouseIRA
    let changed = computeTax(changedInputs)

    return PotentialSavings(
        additional401k: additional401k,
        additionalIRA: additionalIRA + additionalSpouseIRA,
        totalAdditional: additional401k + additionalIRA + additionalSpouseIRA,
        taxSavings: max(0, totalIncomeTax(inputs, base) - totalIncomeTax(changedInputs, changed)),
        marginalRate: base.marginalRate,
        newMarginalRate: changed.marginalRate,
        currentTaxableIncome: base.taxableIncome,
        newTaxableIncome: changed.taxableIncome
    )
}

/// Federal (and, when a state is selected, state) tax estimate for a set of inputs.
public func calculateTax(_ inputs: TaxInputs) -> TaxCalculationResult {
    let isJoint = inputs.filingStatus == .marriedJointly
    let core = computeTax(inputs)

    let spouseIraContributions = isJoint ? inputs.spouseIraContributions : 0
    let spouseRetirementContributions = isJoint ? inputs.spouseRetirementContributions : 0
    let retirement = retirementSplit(inputs)
    let fsa = totalFsa(inputs)

    // Summed in the same order as the TS version so the floats match exactly
    var totalDeductions = retirement.preTax
    totalDeductions += retirement.spousePreTax
    totalDeductions += core.iraDeduction
    totalDeductions += inputs.hsaContributions
    totalDeductions += inputs.healthInsurancePremiums
    totalDeductions += fsa
    totalDeductions += core.studentLoanDeduction
    totalDeductions += totalEducatorExpenses(inputs)

    var totalContributions = inputs.retirementContributions
    totalContributions += spouseRetirementContributions
    totalContributions += inputs.iraContributions
    totalContributions += spouseIraContributions
    totalContributions += inputs.hsaContributions
    totalContributions += inputs.healthInsurancePremiums
    totalContributions += fsa

    let limits = contributionLimits(inputs)
    let retirementLimit = limits.retirement
    let iraLimit = limits.ira
    let spouseIraLimit = limits.spouseIra

    let payroll = calculatePayrollTax(inputs)
    let stateTax = calculateStateTax(inputs, federalAgi: core.agi, payrollWages: payroll.payrollWages,
                                     taxableSocialSecurity: core.taxableSocialSecurity)
    let stateIncomeTax = stateTax?.incomeTax ?? 0
    let statePayrollTax = stateTax?.disabilityInsurance ?? 0
    let totalIncome = inputs.grossIncome + inputs.pensionIncome + inputs.socialSecurityBenefits

    // A 401(k) comes out of your own pay
    let yourWages = inputs.grossIncome - (isJoint ? inputs.spouseWages : 0)
    let maxAdditional401k = yourWages > 0 ? max(0, retirementLimit - inputs.retirementContributions) : 0
    let maxAdditionalIRA = max(0, iraLimit - inputs.iraContributions)
    let maxAdditionalSpouseIRA = isJoint ? max(0, spouseIraLimit - spouseIraContributions) : 0

    return TaxCalculationResult(
        magi: core.magi,
        agi: core.agi,
        taxableSocialSecurity: core.taxableSocialSecurity,
        iraDeduction: core.iraDeduction,
        iraDeductionInfo: core.iraDeductionInfo,
        spouseIraDeductionInfo: core.spouseIraDeductionInfo,
        studentLoanDeduction: core.studentLoanDeduction,
        standardDeduction: core.standardDeduction,
        seniorDeduction: core.seniorDeduction,
        tipsDeduction: core.tipsDeduction,
        overtimeDeduction: core.overtimeDeduction,
        carLoanInterestDeduction: core.carLoanInterestDeduction,
        charitableDeduction: core.charitableDeduction,
        taxableIncome: core.taxableIncome,
        taxBeforeCredits: core.taxBeforeCredits,
        dependentCredit: core.dependentCredit,
        taxObligation: core.taxObligation,
        refundableChildCredit: core.refundableChildCredit,
        netIncomeTax: core.netIncomeTax,
        marginalRate: core.marginalRate,
        grossIncome: inputs.grossIncome,
        pensionIncome: inputs.pensionIncome,
        socialSecurityBenefits: inputs.socialSecurityBenefits,
        totalIncome: totalIncome,
        retirementContributions: inputs.retirementContributions,
        spouseRetirementContributions: spouseRetirementContributions,
        iraContributions: inputs.iraContributions,
        spouseIraContributions: spouseIraContributions,
        hsaContributions: inputs.hsaContributions,
        healthInsurancePremiums: inputs.healthInsurancePremiums,
        fsaContributions: inputs.fsaContributions,
        studentLoanInterest: inputs.studentLoanInterest,
        educatorExpenses: inputs.educatorExpenses,
        totalDeductions: totalDeductions,
        rothCatchUpContributions: retirement.roth,
        totalContributions: totalContributions,
        effectiveRate: totalIncome > 0 ? (core.netIncomeTax / totalIncome) * 100 : 0,
        payrollWages: payroll.payrollWages,
        socialSecurityTax: payroll.socialSecurityTax,
        medicareTax: payroll.medicareTax,
        payrollTax: payroll.payrollTax,
        stateTax: stateTax,
        stateIncomeTax: stateIncomeTax,
        statePayrollTax: statePayrollTax,
        takeHomePay: totalIncome - core.netIncomeTax - payroll.payrollTax - totalContributions -
            stateIncomeTax - statePayrollTax,
        bracketInfo: getBracketInfo(core.bracket),
        year: inputs.year,
        potentialSavings401k: maxAdditional401k > 0
            ? estimateTaxSavings(inputs, additional401k: min(1000, maxAdditional401k), additionalIRA: 0) : nil,
        potentialSavingsIRA: maxAdditionalIRA > 0
            ? estimateTaxSavings(inputs, additional401k: 0, additionalIRA: min(1000, maxAdditionalIRA)) : nil,
        potentialSavingsMax401k: maxAdditional401k > 0
            ? estimateTaxSavings(inputs, additional401k: maxAdditional401k, additionalIRA: 0) : nil,
        potentialSavingsMaxIRA: maxAdditionalIRA > 0
            ? estimateTaxSavings(inputs, additional401k: 0, additionalIRA: maxAdditionalIRA) : nil,
        maxAdditional401k: maxAdditional401k,
        maxAdditionalIRA: maxAdditionalIRA,
        maxAdditionalSpouseIRA: maxAdditionalSpouseIRA,
        retirementLimit: retirementLimit,
        iraLimit: iraLimit
    )
}

// MARK: - IRA recommendation with savings (hooks/useTaxCalculator.ts)

public struct IRARecommendation: Sendable, Equatable {
    public let recommendations: IRAContributionRecommendations
    /// Tax saved by putting `recommendedTrad` in a Traditional IRA instead of nothing
    public let estimatedTaxSavings: Double
}

/// Taxable compensation for IRA purposes: wages less pre-tax payroll deductions. Pensions and
/// Social Security don't count.
public func iraCompensation(_ inputs: TaxInputs) -> Double {
    taxableWages(inputs, retirementSplit(inputs))
}

/// The web hook's Traditional/Roth recommendation, for you or (on a joint return) your spouse.
public func calculateIRARecommendation(
    inputs: TaxInputs,
    result: TaxCalculationResult,
    forSpouse: Bool = false
) -> IRARecommendation? {
    if forSpouse && inputs.filingStatus != .marriedJointly { return nil }

    // Spousal IRA: the couple's compensation, less what your own IRA can use
    var compensation = iraCompensation(inputs)
    if forSpouse {
        let yours = calculateIRARecommendation(inputs: inputs, result: result)?.recommendations.globalLimit ?? 0
        compensation = max(0, compensation - max(yours, inputs.iraContributions))
    }

    let rec = calculateIRAContributionRecommendations(
        magi: result.magi,
        filingStatus: inputs.filingStatus,
        isCoveredByEmployerPlan: forSpouse ? inputs.isSpouseCoveredByPlan : inputs.isCoveredByPlan,
        isSpouseCoveredByEmployerPlan: forSpouse ? inputs.isCoveredByPlan : inputs.isSpouseCoveredByPlan,
        year: inputs.year,
        isEligibleForCatchUp: forSpouse ? inputs.spouseAgeGroup.isAge50Plus : inputs.ageGroup.isAge50Plus,
        iraContribution: forSpouse ? inputs.spouseIraContributions : inputs.iraContributions,
        compensation: compensation
    )

    var base = inputs
    let savings: PotentialSavings
    if forSpouse {
        base.spouseIraContributions = 0
        savings = estimateTaxSavings(base, additional401k: 0, additionalIRA: 0, additionalSpouseIRA: rec.recommendedTrad)
    } else {
        base.iraContributions = 0
        savings = estimateTaxSavings(base, additional401k: 0, additionalIRA: rec.recommendedTrad)
    }
    return IRARecommendation(recommendations: rec, estimatedTaxSavings: savings.taxSavings)
}
