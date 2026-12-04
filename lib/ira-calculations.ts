import { TAX_YEAR_DATA, type TaxYear, type FilingStatus, type IRALimitSet } from './data';
import { getTaxYearData } from './utils';

export interface IRADeductionInfo {
    deductibleAmount: number;
    isFullyDeductible: boolean;
    isPartiallyDeductible: boolean;
    isNonDeductible: boolean;
    maxContribution: number;
}

export interface RothEligibility {
    isEligible: boolean;
    maxContribution: number;
    phaseOutPercentage: number;
    allowedContribution?: number;
}

export interface IRAContributionRecommendations {
    recommendedTrad: number;
    recommendedRoth: number;
    remainingSpace: number;
    /** This person's total IRA room (Traditional + Roth): the annual limit, capped at taxable compensation */
    globalLimit: number;
    /** The annual limit before the compensation cap ($7,000 / $7,500, plus catch-up) */
    annualLimit: number;
    /** Room that fits in neither a deductible Traditional nor a direct Roth contribution */
    nonDeductibleRoom: number;
    /** Direct Roth room at this income before any Traditional contribution (Worksheet 2-2 line 8) */
    rothAllowed: number;
    tradDeductibleLimit: number;
    rothEligible: boolean;
    rothPhaseOutPercentage: number;
}

/**
 * IRS worksheets (Pub 590-A): a reduced limit that isn't a multiple of $10 rounds
 * up to the next $10, and any amount above $0 but under $200 becomes $200.
 * Rounds to cents first so float noise (3,500.0000001) can't add $10.
 */
function roundReducedLimit(amount: number): number {
    const cents = Math.round(amount * 100) / 100;
    let rounded = Math.ceil(cents / 10) * 10;
    if (rounded > 0 && rounded < 200) rounded = 200;
    return Math.max(0, rounded);
}

/**
 * Calculate Traditional IRA deductible amount based on MAGI and coverage status
 */
export function calculateTraditionalIRADeductible(
    magi: number,
    filingStatus: FilingStatus,
    isCoveredByEmployerPlan: boolean,
    isSpouseCoveredByEmployerPlan: boolean,
    iraContribution: number,
    year: TaxYear,
    isEligibleForCatchUp = false
): IRADeductionInfo {
    const yearData = getTaxYearData(year);
    const maxContribution = isEligibleForCatchUp ? yearData.iraLimit.max : yearData.iraLimit.standard;
    
    let lowerLimit: number | null = null;
    let upperLimit: number | null = null;
    let phaseOutRange: number | null = null;
    
    // Determine limits based on filing status and coverage
    if (filingStatus === 'marriedJointly' && isCoveredByEmployerPlan) {
        const limits = yearData.traditionalIraDeductionLimits.marriedBothCovered as IRALimitSet;
        lowerLimit = limits.full || limits.phaseOutStart;
        upperLimit = limits.phaseOutEnd;
        phaseOutRange = upperLimit - lowerLimit;
    } else if (filingStatus === 'marriedJointly' && !isCoveredByEmployerPlan && isSpouseCoveredByEmployerPlan) {
        const limits = yearData.traditionalIraDeductionLimits.marriedOneCovered as IRALimitSet;
        lowerLimit = limits.full || limits.phaseOutStart;
        upperLimit = limits.phaseOutEnd;
        phaseOutRange = upperLimit - lowerLimit;
    } else if ((filingStatus === 'single' || filingStatus === 'headOfHousehold') && !isCoveredByEmployerPlan) {
        return {
            deductibleAmount: Math.min(iraContribution, maxContribution),
            isFullyDeductible: true,
            isPartiallyDeductible: false,
            isNonDeductible: false,
            maxContribution: maxContribution
        };
    } else if (filingStatus === 'marriedJointly' && !isCoveredByEmployerPlan && !isSpouseCoveredByEmployerPlan) {
        return {
            deductibleAmount: Math.min(iraContribution, maxContribution),
            isFullyDeductible: true,
            isPartiallyDeductible: false,
            isNonDeductible: false,
            maxContribution: maxContribution
        };
    } else if (filingStatus === 'marriedSeparately' && !isCoveredByEmployerPlan && !isSpouseCoveredByEmployerPlan) {
        return {
            deductibleAmount: Math.min(iraContribution, maxContribution),
            isFullyDeductible: true,
            isPartiallyDeductible: false,
            isNonDeductible: false,
            maxContribution: maxContribution
        };
    } else if ((filingStatus === 'single' || filingStatus === 'headOfHousehold') && isCoveredByEmployerPlan) {
        const limits = (filingStatus === 'single' 
            ? yearData.traditionalIraDeductionLimits.singleCovered 
            : yearData.traditionalIraDeductionLimits.headOfHouseholdCovered) as IRALimitSet;
        lowerLimit = limits.full || limits.phaseOutStart;
        upperLimit = limits.phaseOutEnd;
        phaseOutRange = upperLimit - lowerLimit;
    } else if (filingStatus === 'marriedSeparately') {
        // Pub 590-A Table 1-3: on a separate return the $0–$10,000 range applies when
        // either spouse is covered (we assume you lived together; living apart all
        // year would use the single range, which is never stricter than this one)
        const limits = yearData.traditionalIraDeductionLimits.marriedSeparateCovered as IRALimitSet;
        lowerLimit = limits.phaseOutStart;
        upperLimit = limits.phaseOutEnd;
        phaseOutRange = upperLimit - lowerLimit;
    } else {
        return {
            deductibleAmount: Math.min(iraContribution, maxContribution),
            isFullyDeductible: true,
            isPartiallyDeductible: false,
            isNonDeductible: false,
            maxContribution: maxContribution
        };
    }
    
    // Full deduction
    if (lowerLimit !== null && magi <= lowerLimit) {
        return {
            deductibleAmount: Math.min(iraContribution, maxContribution),
            isFullyDeductible: true,
            isPartiallyDeductible: false,
            isNonDeductible: false,
            maxContribution: maxContribution
        };
    }
    
    // No deduction
    if (upperLimit !== null && magi >= upperLimit) {
        return {
            deductibleAmount: 0,
            isFullyDeductible: false,
            isPartiallyDeductible: false,
            isNonDeductible: true,
            maxContribution: maxContribution
        };
    }
    
    // Partial deduction - calculate with IRS rules
    if (phaseOutRange === null) {
        return {
            deductibleAmount: 0,
            isFullyDeductible: false,
            isPartiallyDeductible: false,
            isNonDeductible: true,
            maxContribution: maxContribution
        };
    }
    
    const difference = upperLimit - magi;
    const ratio = difference / phaseOutRange;
    const rawAmount = ratio * maxContribution;
    
    let finalAmount = roundReducedLimit(rawAmount);
    finalAmount = Math.min(finalAmount, iraContribution, maxContribution);
    finalAmount = Math.max(0, finalAmount);
    
    return {
        deductibleAmount: finalAmount,
        isFullyDeductible: false,
        isPartiallyDeductible: true,
        isNonDeductible: false,
        maxContribution: maxContribution
    };
}

/**
 * Check Roth IRA eligibility
 */
export function checkRothIRAEligibility(
    magi: number,
    filingStatus: FilingStatus,
    year: TaxYear,
    isEligibleForCatchUp = false,
    /** Taxable compensation; Worksheet 2-2 line 6 reduces the lesser of the limit or this */
    compensation = Infinity
): RothEligibility {
    const yearData = getTaxYearData(year);
    const limits = yearData.rothIraLimits;
    const annualLimit = isEligibleForCatchUp ? yearData.iraLimit.max : yearData.iraLimit.standard;
    const maxContribution = Math.max(0, Math.min(annualLimit, Math.floor(compensation)));
    
    let limitSet;
    if (filingStatus === 'single' || filingStatus === 'headOfHousehold') {
        limitSet = filingStatus === 'single' ? limits.single : limits.headOfHousehold;
    } else if (filingStatus === 'marriedJointly') {
        limitSet = limits.marriedJointly;
    } else if (filingStatus === 'marriedSeparately') {
        limitSet = limits.marriedSeparately;
    } else {
        return { isEligible: false, maxContribution: maxContribution, phaseOutPercentage: 0 };
    }
    
    if (magi < limitSet.phaseOutStart) {
        return { isEligible: true, maxContribution: maxContribution, phaseOutPercentage: 100 };
    }
    
    if (magi >= limitSet.phaseOutEnd) {
        return { isEligible: false, maxContribution: maxContribution, phaseOutPercentage: 0 };
    }
    
    // Partial eligibility
    const phaseOutRange = limitSet.phaseOutEnd - limitSet.phaseOutStart;
    const amountOverStart = magi - limitSet.phaseOutStart;
    const phaseOutPercentage = Math.max(0, 100 - (amountOverStart / phaseOutRange * 100));
    // IRS worksheet (Pub 590-A): round the reduced limit up to the next $10,
    // and allow at least $200 while any contribution is allowed
    // Reduction = limit × (MAGI − start) / range, so this is the same as Worksheet 2-2
    const reduction = maxContribution * (amountOverStart / phaseOutRange);
    const allowedContribution = Math.min(roundReducedLimit(maxContribution - reduction), maxContribution);
    
    return { 
        isEligible: true, 
        maxContribution: maxContribution, 
        phaseOutPercentage: phaseOutPercentage,
        allowedContribution: allowedContribution
    };
}

/**
 * Calculate IRA contribution recommendations (Traditional vs Roth split)
 */
export function calculateIRAContributionRecommendations(
    magi: number,
    filingStatus: FilingStatus,
    isCoveredByEmployerPlan: boolean,
    isSpouseCoveredByEmployerPlan: boolean,
    year: TaxYear,
    isEligibleForCatchUp: boolean,
    iraContribution = 0,
    /**
     * Taxable compensation available for this person's IRA (wages after pre-tax
     * payroll deductions). Contributions can't exceed it; on a joint return pass
     * the couple's compensation minus what the other spouse puts in.
     */
    compensation = Infinity
): IRAContributionRecommendations {
    const yearData = getTaxYearData(year);
    const annualLimit = isEligibleForCatchUp ? yearData.iraLimit.max : yearData.iraLimit.standard;
    const globalLimit = Math.max(0, Math.min(annualLimit, Math.floor(compensation)));

    const tradDeductionInfo = calculateTraditionalIRADeductible(
        magi,
        filingStatus,
        isCoveredByEmployerPlan,
        isSpouseCoveredByEmployerPlan,
        globalLimit,
        year,
        isEligibleForCatchUp
    );
    
    const tradDeductibleLimit = tradDeductionInfo.deductibleAmount;
    const recommendedTrad = Math.min(tradDeductibleLimit, globalLimit);
    const remainingSpace = Math.max(0, globalLimit - recommendedTrad);
    
    const rothEligibility = checkRothIRAEligibility(magi, filingStatus, year, isEligibleForCatchUp, compensation);
    
    // Worksheet 2-2 lines 9–11: the Roth limit is also cut by what goes in the Traditional IRA
    const rothAllowed = rothEligibility.isEligible
        ? (rothEligibility.allowedContribution ?? rothEligibility.maxContribution)
        : 0;
    const recommendedRoth = Math.min(remainingSpace, rothAllowed);

    return {
        recommendedTrad: recommendedTrad,
        recommendedRoth: recommendedRoth,
        remainingSpace: remainingSpace,
        globalLimit: globalLimit,
        annualLimit: annualLimit,
        nonDeductibleRoom: Math.max(0, globalLimit - recommendedTrad - recommendedRoth),
        rothAllowed: rothAllowed,
        tradDeductibleLimit: tradDeductibleLimit,
        rothEligible: rothEligibility.isEligible,
        rothPhaseOutPercentage: rothEligibility.phaseOutPercentage
    };
}


/**
 * Plain-language next steps for one person's IRA, built from the recommendation.
 * Never suggests a Traditional contribution for its deduction unless some of it
 * is deductible, and never suggests a direct Roth past the income limit.
 */
export function iraCoaching(
    rec: IRAContributionRecommendations,
    year: TaxYear,
    estimatedTaxSavings: number,
    who: 'you' | 'your spouse' = 'you',
    today: Date = new Date()
): string[] {
    const money = (n: number) =>
        n.toLocaleString('en-US', { style: 'currency', currency: 'USD', maximumFractionDigits: 0 });
    // Pub 590-A: contributions for a year are due by the return's due date, not counting
    // extensions: April 15 of the next year for most people (later if the 15th is a
    // weekend or holiday, so treat the whole of April 15 as open)
    const next = Number(year) + 1;
    const deadlinePassed = today.getTime() >= new Date(next, 3, 16).getTime();
    const deadline = deadlinePassed
        ? `The deadline to contribute for ${year} was April 15, ${next}, so this shows what ${year} allowed.`
        : `You have until April 15, ${next} to contribute for ${year} (extensions don't add time).`;
    const savings = estimatedTaxSavings > 0 ? ` That lowers the tax bill by about ${money(estimatedTaxSavings)}.` : '';
    const { recommendedTrad: trad, recommendedRoth: roth, globalLimit: limit, nonDeductibleRoom: rest } = rec;

    if (limit <= 0) {
        return [who === 'you'
            ? "IRA contributions need earned income: wages left after pre-tax deductions. Pensions and Social Security don't count."
            : "There's no earned income left on the return for a spouse IRA after the first IRA."];
    }

    const tips: string[] = [];
    if (trad >= limit) {
        tips.push(`Put the full ${money(limit)} in a Traditional IRA. All of it is deductible.${savings}`);
        if (rec.rothAllowed > 0) {
            tips.push(rec.rothAllowed >= limit
                ? 'A Roth IRA is also open at this income: no deduction now, but tax-free withdrawals in retirement. You can split the limit between the two any way you like.'
                : `A Roth IRA is also open, up to ${money(rec.rothAllowed)} at this income: no deduction now, but tax-free withdrawals in retirement.`);
        }
    } else if (trad > 0 && roth > 0) {
        tips.push(`Split it: put ${money(trad)} in a Traditional IRA (the part you can deduct) and ${money(roth)} in a Roth IRA. They share one ${money(limit)} limit.${savings}`);
    } else if (trad > 0) {
        tips.push(`Put ${money(trad)} in a Traditional IRA. That's the part you can deduct at this income.${savings}`);
    } else if (roth > 0) {
        tips.push(roth >= limit
            ? `Skip the Traditional IRA: it won't lower the tax bill at this income. Put the full ${money(roth)} in a Roth IRA instead.`
            : `Skip the Traditional IRA: it won't lower the tax bill at this income. A Roth IRA can take up to ${money(roth)} (the Roth limit shrinks at this income).`);
    }

    if (rest > 0) {
        tips.push(trad === 0 && roth === 0
            ? `A backdoor Roth may fit: contribute ${money(limit)} to a non-deductible Traditional IRA, then convert it to a Roth. It works best when ${who === 'you' ? 'you have' : 'your spouse has'} no other pre-tax IRA balance (pro-rata rule).`
            : `The other ${money(rest)} can't go in a Roth directly at this income. It can go in a Traditional IRA as a non-deductible contribution (file Form 8606), or be skipped.`);
    }

    tips.push(deadline);
    return tips;
}
