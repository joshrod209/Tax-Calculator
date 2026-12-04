// Port of lib/limits.ts: limits that depend on age, plan coverage and last year's pay, and the
// clean-up both apps run on form values before calculating. fixtures/tax-cases.json
// (limitCases, normalizeCases) runs against both.
import Foundation

/// Age on December 31 of the tax year, grouped by what the rules change: the 50+ catch-up,
/// the 55+ HSA catch-up, the larger 401(k) catch-up at 60 to 63, and the 65+ deductions.
/// 55–59 and 64 get the same treatment; 64 is listed so nobody has to guess.
public enum AgeGroup: String, CaseIterable, Codable, Sendable, Identifiable {
    case under50
    case age50To54 = "50to54"
    case age55To59 = "55to59"
    case age60To63 = "60to63"
    case age64 = "64"
    case age65Plus = "65plus"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .under50: return "Under 50"
        case .age50To54: return "50 to 54"
        case .age55To59: return "55 to 59"
        case .age60To63: return "60 to 63"
        case .age64: return "64"
        case .age65Plus: return "65 or older"
        }
    }

    /// 401(k) and IRA catch-up
    public var isAge50Plus: Bool { self != .under50 }
    /// HSA catch-up
    public var isAge55Plus: Bool { self == .age55To59 || self == .age60To63 || self == .age64 || self == .age65Plus }
    /// The larger 401(k) catch-up (SECURE 2.0)
    public var isAge60To63: Bool { self == .age60To63 }
    /// Extra standard deduction, senior deduction, California senior credit
    public var isAge65Plus: Bool { self == .age65Plus }
}

public struct ContributionLimits: Codable, Sendable, Equatable {
    /// 401(k)/403(b) deferrals, with any catch-up
    public let retirement: Double
    public let spouseRetirement: Double
    /// How much of the 401(k) can go in pre-tax: the base limit once catch-ups have to be Roth
    public let retirementPreTax: Double
    public let spouseRetirementPreTax: Double
    public let ira: Double
    public let spouseIra: Double
    /// HSA for the coverage type plus $1,000 for each person 55+ on the plan; 0 with no coverage
    public let hsa: Double
    /// Health FSA, per person: each spouse through their own employer
    public let fsa: Double
    /// Educator expenses, per educator
    public let educator: Double
    /// Last year's pay above which catch-ups have to be Roth, or nil before the rule starts
    public let rothCatchUpWageThreshold: Double?
}

public func contributionLimits(_ inputs: TaxInputs) -> ContributionLimits {
    let data = getTaxYearData(inputs.year)
    let r = data.retirementLimit
    let threshold = r.rothCatchUpWageThreshold

    // 60 to 63 replaces the regular catch-up rather than adding to it
    func deferrals(_ age: AgeGroup) -> Double {
        r.standard + (age.isAge60To63 ? r.superCatchUp : age.isAge50Plus ? r.catchUp : 0)
    }
    func preTax(_ age: AgeGroup, _ highEarner: Bool) -> Double {
        threshold != nil && highEarner ? r.standard : deferrals(age)
    }
    func ira(_ age: AgeGroup) -> Double { age.isAge50Plus ? data.iraLimit.max : data.iraLimit.standard }

    // On family coverage a spouse 55+ adds their own catch-up (into their own HSA)
    let h = data.hsaLimit
    let family = inputs.hsaCoverageType == .family
    let hsa: Double = inputs.hsaCoverageType == .none
        ? 0
        : (family ? h.family : h.selfOnly) +
            (inputs.ageGroup.isAge55Plus ? h.catchUp : 0) +
            (family && inputs.filingStatus == .marriedJointly && inputs.spouseAgeGroup.isAge55Plus ? h.catchUp : 0)

    return ContributionLimits(
        retirement: deferrals(inputs.ageGroup),
        spouseRetirement: deferrals(inputs.spouseAgeGroup),
        retirementPreTax: preTax(inputs.ageGroup, inputs.isHighEarnerLastYear),
        spouseRetirementPreTax: preTax(inputs.spouseAgeGroup, inputs.isSpouseHighEarnerLastYear),
        ira: ira(inputs.ageGroup),
        spouseIra: ira(inputs.spouseAgeGroup),
        hsa: hsa,
        fsa: data.fsaLimit,
        educator: data.educatorExpensesLimit,
        rothCatchUpWageThreshold: threshold
    )
}

public struct RetirementSplit: Sendable, Equatable {
    /// Your 401(k) that lowers taxable income
    public let preTax: Double
    public let spousePreTax: Double
    /// Catch-up that has to go in as Roth: set aside from pay but still taxed
    public let roth: Double
}

/// From 2026, someone whose pay from the employer last year was over the threshold makes any
/// catch-up as Roth (IRC §414(v)(7)), so only the base limit lowers taxable income.
public func retirementSplit(_ inputs: TaxInputs) -> RetirementSplit {
    let limits = contributionLimits(inputs)
    let isJoint = inputs.filingStatus == .marriedJointly
    let rothApplies = limits.rothCatchUpWageThreshold != nil
    let yours = inputs.retirementContributions
    let spouses = isJoint ? inputs.spouseRetirementContributions : 0
    let preTax = rothApplies && inputs.isHighEarnerLastYear ? min(yours, limits.retirementPreTax) : yours
    let spousePreTax = rothApplies && isJoint && inputs.isSpouseHighEarnerLastYear
        ? min(spouses, limits.spouseRetirementPreTax)
        : spouses
    return RetirementSplit(preTax: preTax, spousePreTax: spousePreTax,
                           roth: max(0, yours - preTax) + max(0, spouses - spousePreTax))
}

extension TaxInputs {
    /// Anyone making 401(k)/403(b) deferrals is an active participant in a workplace plan
    /// (Pub 590-A), so they're covered for the Traditional IRA deduction whatever the switch says.
    public var isCoveredByPlan: Bool { isCoveredByEmployerPlan || retirementContributions > 0 }

    public var isSpouseCoveredByPlan: Bool {
        isSpouseCoveredByEmployerPlan || (filingStatus == .marriedJointly && spouseRetirementContributions > 0)
    }

    /// The values the calculation should use: inside the limits the form shows, with fields the
    /// form hides for this filing status or coverage cleared. Hidden or out-of-date values never
    /// count. The iPhone app stores the result; the web app keeps what was typed and calculates
    /// from this, so switching back restores it.
    public func normalized() -> TaxInputs {
        var i = self
        let isJoint = i.filingStatus == .marriedJointly
        if !isJoint {
            i.spouseWages = 0
            i.spouseAgeGroup = .under50
            i.spouseRetirementContributions = 0
            i.spouseIraContributions = 0
            i.isSpouseNonDeductibleIRA = false
            i.isSpouseHighEarnerLastYear = false
            i.spouseFsaContributions = 0
            i.spouseEducatorExpenses = 0
        }
        // A separate return still asks about the spouse's plan: it sets the IRA deduction range
        if !isJoint && i.filingStatus != .marriedSeparately { i.isSpouseCoveredByEmployerPlan = false }
        // The spouse 401(k) row only shows once the spouse is marked covered
        if !i.isSpouseCoveredByEmployerPlan { i.spouseRetirementContributions = 0 }
        if i.hsaCoverageType == .none { i.hsaContributions = 0 }

        let limits = contributionLimits(i)
        func clamp(_ value: Double, _ limit: Double) -> Double { min(max(0, value), limit) }
        i.retirementContributions = clamp(i.retirementContributions, limits.retirement)
        i.spouseRetirementContributions = clamp(i.spouseRetirementContributions, limits.spouseRetirement)
        i.iraContributions = clamp(i.iraContributions, limits.ira)
        i.spouseIraContributions = clamp(i.spouseIraContributions, limits.spouseIra)
        i.hsaContributions = clamp(i.hsaContributions, limits.hsa)
        i.fsaContributions = clamp(i.fsaContributions, limits.fsa)
        i.spouseFsaContributions = clamp(i.spouseFsaContributions, limits.fsa)
        i.educatorExpenses = clamp(i.educatorExpenses, limits.educator)
        i.spouseEducatorExpenses = clamp(i.spouseEducatorExpenses, limits.educator)
        i.studentLoanInterest = max(0, i.studentLoanInterest)
        i.pensionIncome = max(0, i.pensionIncome)
        i.socialSecurityBenefits = max(0, i.socialSecurityBenefits)
        i.spouseWages = clamp(i.spouseWages, i.grossIncome)
        // Tips and overtime are part of wages, so together they can't exceed them
        i.qualifiedTips = clamp(i.qualifiedTips, i.grossIncome)
        i.qualifiedOvertime = clamp(i.qualifiedOvertime, i.grossIncome - i.qualifiedTips)
        if i.state == .none { i.isRenter = false }
        return i
    }
}
