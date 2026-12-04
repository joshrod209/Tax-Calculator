// Port of lib/ira-calculations.ts
import Foundation

public struct IRADeductionInfo: Codable, Sendable, Equatable {
    public let deductibleAmount: Double
    public let isFullyDeductible: Bool
    public let isPartiallyDeductible: Bool
    public let isNonDeductible: Bool
    public let maxContribution: Double

    static func full(_ amount: Double, max: Double) -> IRADeductionInfo {
        IRADeductionInfo(deductibleAmount: amount, isFullyDeductible: true, isPartiallyDeductible: false,
                         isNonDeductible: false, maxContribution: max)
    }

    static func none(max: Double) -> IRADeductionInfo {
        IRADeductionInfo(deductibleAmount: 0, isFullyDeductible: false, isPartiallyDeductible: false,
                         isNonDeductible: true, maxContribution: max)
    }
}

public struct RothEligibility: Codable, Sendable, Equatable {
    public let isEligible: Bool
    public let maxContribution: Double
    public let phaseOutPercentage: Double
    public let allowedContribution: Double?
}

public struct IRAContributionRecommendations: Codable, Sendable, Equatable {
    public let recommendedTrad: Double
    public let recommendedRoth: Double
    public let remainingSpace: Double
    /// This person's total IRA room (Traditional + Roth): the annual limit, capped at taxable compensation
    public let globalLimit: Double
    /// The annual limit before the compensation cap
    public let annualLimit: Double
    /// Room that fits in neither a deductible Traditional nor a direct Roth contribution
    public let nonDeductibleRoom: Double
    /// Direct Roth room at this income before any Traditional contribution (Worksheet 2-2 line 8)
    public let rothAllowed: Double
    public let tradDeductibleLimit: Double
    public let rothEligible: Bool
    public let rothPhaseOutPercentage: Double
}

/// IRS worksheets (Pub 590-A): a reduced limit that isn't a multiple of $10 rounds up
/// to the next $10, and any amount above $0 but under $200 becomes $200. Rounds to cents
/// first so float noise (3,500.0000001) can't add $10.
func roundReducedLimit(_ amount: Double) -> Double {
    let cents = (amount * 100).rounded() / 100
    var rounded = (cents / 10).rounded(.up) * 10
    if rounded > 0 && rounded < 200 { rounded = 200 }
    return Swift.max(0, rounded)
}

/// Traditional IRA deductible amount based on MAGI and workplace-plan coverage.
public func calculateTraditionalIRADeductible(
    magi: Double,
    filingStatus: FilingStatus,
    isCoveredByEmployerPlan: Bool,
    isSpouseCoveredByEmployerPlan: Bool,
    iraContribution: Double,
    year: TaxYear,
    isEligibleForCatchUp: Bool = false
) -> IRADeductionInfo {
    let data = getTaxYearData(year)
    let maxContribution = isEligibleForCatchUp ? data.iraLimit.max : data.iraLimit.standard
    let limits = data.traditionalIraDeductionLimits
    let fullAmount = Swift.min(iraContribution, maxContribution)

    let limitSet: IRALimitSet
    var useFull = true
    switch (filingStatus, isCoveredByEmployerPlan, isSpouseCoveredByEmployerPlan) {
    case (.marriedJointly, true, _):
        limitSet = limits.marriedBothCovered
    case (.marriedJointly, false, true):
        limitSet = limits.marriedOneCovered
    case (.single, true, _):
        limitSet = limits.singleCovered
    case (.headOfHousehold, true, _):
        limitSet = limits.headOfHouseholdCovered
    case (.marriedSeparately, true, _), (.marriedSeparately, false, true):
        // Pub 590-A Table 1-3: on a separate return the $0–$10,000 range applies when
        // either spouse is covered (assumes you lived together; living apart all year
        // would use the single range, which is never stricter)
        limitSet = limits.marriedSeparateCovered
        useFull = false
    default:
        // Nobody on the return is covered by a workplace plan
        return .full(fullAmount, max: maxContribution)
    }

    // `full || phaseOutStart` in TS: 0 or nil falls back to phaseOutStart
    let lowerLimit: Double
    if useFull, let full = limitSet.full, full != 0 {
        lowerLimit = full
    } else {
        lowerLimit = limitSet.phaseOutStart
    }
    let upperLimit = limitSet.phaseOutEnd
    let phaseOutRange = upperLimit - lowerLimit

    if magi <= lowerLimit { return .full(fullAmount, max: maxContribution) }
    if magi >= upperLimit { return .none(max: maxContribution) }

    let ratio = (upperLimit - magi) / phaseOutRange
    var amount = roundReducedLimit(ratio * maxContribution)
    amount = Swift.max(0, Swift.min(amount, iraContribution, maxContribution))

    return IRADeductionInfo(deductibleAmount: amount, isFullyDeductible: false, isPartiallyDeductible: true,
                            isNonDeductible: false, maxContribution: maxContribution)
}

public func checkRothIRAEligibility(
    magi: Double,
    filingStatus: FilingStatus,
    year: TaxYear,
    isEligibleForCatchUp: Bool = false,
    /// Taxable compensation; Worksheet 2-2 line 6 reduces the lesser of the limit or this
    compensation: Double = .infinity
) -> RothEligibility {
    let data = getTaxYearData(year)
    let annualLimit = isEligibleForCatchUp ? data.iraLimit.max : data.iraLimit.standard
    let maxContribution = Swift.max(0, Swift.min(annualLimit, compensation.rounded(.down)))
    let limitSet = data.rothIraLimits[filingStatus]

    if magi < limitSet.phaseOutStart {
        return RothEligibility(isEligible: true, maxContribution: maxContribution, phaseOutPercentage: 100, allowedContribution: nil)
    }
    if magi >= limitSet.phaseOutEnd {
        return RothEligibility(isEligible: false, maxContribution: maxContribution, phaseOutPercentage: 0, allowedContribution: nil)
    }

    let range = limitSet.phaseOutEnd - limitSet.phaseOutStart
    let over = magi - limitSet.phaseOutStart
    let percentage = Swift.max(0, 100 - (over / range * 100))
    // IRS worksheet (Pub 590-A): round the reduced limit up to the next $10,
    // and allow at least $200 while any contribution is allowed
    let allowed = Swift.min(roundReducedLimit(maxContribution - maxContribution * (over / range)), maxContribution)
    return RothEligibility(isEligible: true, maxContribution: maxContribution, phaseOutPercentage: percentage, allowedContribution: allowed)
}

/// Traditional vs Roth split for this year's IRA space.
public func calculateIRAContributionRecommendations(
    magi: Double,
    filingStatus: FilingStatus,
    isCoveredByEmployerPlan: Bool,
    isSpouseCoveredByEmployerPlan: Bool,
    year: TaxYear,
    isEligibleForCatchUp: Bool,
    iraContribution: Double = 0,
    /// Taxable compensation available for this person's IRA. Contributions can't exceed it;
    /// on a joint return pass the couple's compensation minus what the other spouse puts in.
    compensation: Double = .infinity
) -> IRAContributionRecommendations {
    let data = getTaxYearData(year)
    let annualLimit = isEligibleForCatchUp ? data.iraLimit.max : data.iraLimit.standard
    let globalLimit = Swift.max(0, Swift.min(annualLimit, compensation.rounded(.down)))

    let trad = calculateTraditionalIRADeductible(
        magi: magi,
        filingStatus: filingStatus,
        isCoveredByEmployerPlan: isCoveredByEmployerPlan,
        isSpouseCoveredByEmployerPlan: isSpouseCoveredByEmployerPlan,
        iraContribution: globalLimit,
        year: year,
        isEligibleForCatchUp: isEligibleForCatchUp
    )

    let tradDeductibleLimit = trad.deductibleAmount
    let recommendedTrad = Swift.min(tradDeductibleLimit, globalLimit)
    let remainingSpace = Swift.max(0, globalLimit - recommendedTrad)

    let roth = checkRothIRAEligibility(magi: magi, filingStatus: filingStatus, year: year,
                                       isEligibleForCatchUp: isEligibleForCatchUp, compensation: compensation)
    // Worksheet 2-2 lines 9–11: the Roth limit is also cut by what goes in the Traditional IRA
    let rothAllowed = roth.isEligible ? (roth.allowedContribution ?? roth.maxContribution) : 0
    let recommendedRoth = Swift.min(remainingSpace, rothAllowed)

    return IRAContributionRecommendations(
        recommendedTrad: recommendedTrad,
        recommendedRoth: recommendedRoth,
        remainingSpace: remainingSpace,
        globalLimit: globalLimit,
        annualLimit: annualLimit,
        nonDeductibleRoom: Swift.max(0, globalLimit - recommendedTrad - recommendedRoth),
        rothAllowed: rothAllowed,
        tradDeductibleLimit: tradDeductibleLimit,
        rothEligible: roth.isEligible,
        rothPhaseOutPercentage: roth.phaseOutPercentage
    )
}

/// Plain-language next steps for one person's IRA, built from the recommendation.
/// Port of `iraCoaching` in lib/ira-calculations.ts: never suggests a Traditional
/// contribution for its deduction unless some is deductible, and never a direct
/// Roth past the income limit.
public func iraCoaching(
    _ rec: IRAContributionRecommendations,
    year: TaxYear,
    estimatedTaxSavings: Double,
    isSpouse: Bool = false,
    today: Date = Date()
) -> [String] {
    let trad = rec.recommendedTrad, roth = rec.recommendedRoth, limit = rec.globalLimit, rest = rec.nonDeductibleRoom
    let savings = estimatedTaxSavings > 0 ? " That lowers the tax bill by about \(formatMoney(estimatedTaxSavings))." : ""

    if limit <= 0 {
        return [isSpouse
            ? "There's no earned income left on the return for a spouse IRA after the first IRA."
            : "IRA contributions need earned income: wages left after pre-tax deductions. Pensions and Social Security don't count."]
    }

    var tips: [String] = []
    if trad >= limit {
        tips.append("Put the full \(formatMoney(limit)) in a Traditional IRA. All of it is deductible.\(savings)")
        if rec.rothAllowed > 0 {
            tips.append(rec.rothAllowed >= limit
                ? "A Roth IRA is also open at this income: no deduction now, but tax-free withdrawals in retirement. You can split the limit between the two any way you like."
                : "A Roth IRA is also open, up to \(formatMoney(rec.rothAllowed)) at this income: no deduction now, but tax-free withdrawals in retirement.")
        }
    } else if trad > 0 && roth > 0 {
        tips.append("Split it: put \(formatMoney(trad)) in a Traditional IRA (the part you can deduct) and \(formatMoney(roth)) in a Roth IRA. They share one \(formatMoney(limit)) limit.\(savings)")
    } else if trad > 0 {
        tips.append("Put \(formatMoney(trad)) in a Traditional IRA. That's the part you can deduct at this income.\(savings)")
    } else if roth > 0 {
        tips.append(roth >= limit
            ? "Skip the Traditional IRA: it won't lower the tax bill at this income. Put the full \(formatMoney(roth)) in a Roth IRA instead."
            : "Skip the Traditional IRA: it won't lower the tax bill at this income. A Roth IRA can take up to \(formatMoney(roth)) (the Roth limit shrinks at this income).")
    }

    if rest > 0 {
        tips.append(trad == 0 && roth == 0
            ? "A backdoor Roth may fit: contribute \(formatMoney(limit)) to a non-deductible Traditional IRA, then convert it to a Roth. It works best when \(isSpouse ? "your spouse has" : "you have") no other pre-tax IRA balance (pro-rata rule)."
            : "The other \(formatMoney(rest)) can't go in a Roth directly at this income. It can go in a Traditional IRA as a non-deductible contribution (file Form 8606), or be skipped.")
    }

    // Pub 590-A: due by the return's due date, not counting extensions: April 15 of the
    // next year for most people (treat the whole of April 15 as open)
    let next = year.rawValue + 1
    let cutoff = Calendar.current.date(from: DateComponents(year: next, month: 4, day: 16)) ?? .distantFuture
    tips.append(today >= cutoff
        ? "The deadline to contribute for \(year.rawValue) was April 15, \(next), so this shows what \(year.rawValue) allowed."
        : "You have until April 15, \(next) to contribute for \(year.rawValue) (extensions don't add time).")
    return tips
}
