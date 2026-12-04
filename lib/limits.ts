// Limits that depend on age, plan coverage and last year's pay, and the clean-up both apps
// run on form values before calculating. Mirrors ios/TaxEngine/Sources/TaxEngine/Limits.swift;
// fixtures/tax-cases.json (limitCases, normalizeCases) runs against both.
import type { TaxInputs } from './tax-calculations';
import { getTaxYearData } from './utils';

/**
 * Age on December 31 of the tax year, grouped by what the rules change: the 50+ catch-up,
 * the 55+ HSA catch-up, the larger 401(k) catch-up at 60 to 63, and the 65+ deductions.
 * 55–59 and 64 get the same treatment; 64 is listed so nobody has to guess.
 */
export type AgeGroup = 'under50' | '50to54' | '55to59' | '60to63' | '64' | '65plus';

export interface AgeFlags {
    /** 401(k) and IRA catch-up */
    isAge50Plus: boolean;
    /** HSA catch-up */
    isAge55Plus: boolean;
    /** The larger 401(k) catch-up (SECURE 2.0) */
    isAge60To63: boolean;
    /** Extra standard deduction, senior deduction, California senior credit */
    isAge65Plus: boolean;
}

export function ageFlags(group: AgeGroup): AgeFlags {
    return {
        isAge50Plus: group !== 'under50',
        isAge55Plus: group === '55to59' || group === '60to63' || group === '64' || group === '65plus',
        isAge60To63: group === '60to63',
        isAge65Plus: group === '65plus'
    };
}

export interface ContributionLimits {
    /** 401(k)/403(b) deferrals, with any catch-up */
    retirement: number;
    spouseRetirement: number;
    /** How much of the 401(k) can go in pre-tax: the base limit once catch-ups have to be Roth */
    retirementPreTax: number;
    spouseRetirementPreTax: number;
    ira: number;
    spouseIra: number;
    /** HSA for the coverage type plus $1,000 for each person 55+ on the plan; 0 with no coverage */
    hsa: number;
    /** Health FSA, per person: each spouse through their own employer */
    fsa: number;
    /** Educator expenses, per educator */
    educator: number;
    /** Last year's pay above which catch-ups have to be Roth, or null before the rule starts */
    rothCatchUpWageThreshold: number | null;
}

type LimitInputs = Pick<TaxInputs,
    'year' | 'filingStatus' | 'ageGroup' | 'spouseAgeGroup' | 'hsaCoverageType' |
    'isHighEarnerLastYear' | 'isSpouseHighEarnerLastYear'>;

export function contributionLimits(inputs: LimitInputs): ContributionLimits {
    const data = getTaxYearData(inputs.year);
    const r = data.retirementLimit;
    const you = ageFlags(inputs.ageGroup);
    const spouse = ageFlags(inputs.spouseAgeGroup);
    const threshold = r.rothCatchUpWageThreshold;

    // 60 to 63 replaces the regular catch-up rather than adding to it
    const deferrals = (f: AgeFlags) => r.standard + (f.isAge60To63 ? r.superCatchUp : f.isAge50Plus ? r.catchUp : 0);
    const preTax = (f: AgeFlags, highEarner: boolean) => (threshold !== null && highEarner ? r.standard : deferrals(f));
    const ira = (f: AgeFlags) => (f.isAge50Plus ? data.iraLimit.max : data.iraLimit.standard);

    // On family coverage a spouse 55+ adds their own catch-up (into their own HSA)
    const h = data.hsaLimit;
    const family = inputs.hsaCoverageType === 'family';
    const hsa = inputs.hsaCoverageType === 'none'
        ? 0
        : (family ? h.family : h.selfOnly) +
            (you.isAge55Plus ? h.catchUp : 0) +
            (family && inputs.filingStatus === 'marriedJointly' && spouse.isAge55Plus ? h.catchUp : 0);

    return {
        retirement: deferrals(you),
        spouseRetirement: deferrals(spouse),
        retirementPreTax: preTax(you, inputs.isHighEarnerLastYear),
        spouseRetirementPreTax: preTax(spouse, inputs.isSpouseHighEarnerLastYear),
        ira: ira(you),
        spouseIra: ira(spouse),
        hsa,
        fsa: data.fsaLimit,
        educator: data.educatorExpensesLimit,
        rothCatchUpWageThreshold: threshold
    };
}

/**
 * Anyone making 401(k)/403(b) deferrals is an active participant in a workplace plan
 * (Pub 590-A), so they're covered for the Traditional IRA deduction whatever the switch says.
 */
export function isCoveredByPlan(inputs: Pick<TaxInputs, 'isCoveredByEmployerPlan' | 'retirementContributions'>): boolean {
    return inputs.isCoveredByEmployerPlan || inputs.retirementContributions > 0;
}

export function isSpouseCoveredByPlan(
    inputs: Pick<TaxInputs, 'filingStatus' | 'isSpouseCoveredByEmployerPlan' | 'spouseRetirementContributions'>
): boolean {
    return inputs.isSpouseCoveredByEmployerPlan ||
        (inputs.filingStatus === 'marriedJointly' && inputs.spouseRetirementContributions > 0);
}

export interface RetirementSplit {
    /** Your 401(k) that lowers taxable income */
    preTax: number;
    spousePreTax: number;
    /** Catch-up that has to go in as Roth: set aside from pay but still taxed */
    roth: number;
}

/**
 * From 2026, someone whose pay from the employer last year was over the threshold makes any
 * catch-up as Roth (IRC §414(v)(7)), so only the base limit lowers taxable income.
 */
export function retirementSplit(inputs: TaxInputs): RetirementSplit {
    const limits = contributionLimits(inputs);
    const isJoint = inputs.filingStatus === 'marriedJointly';
    const rothApplies = limits.rothCatchUpWageThreshold !== null;
    const yours = inputs.retirementContributions;
    const spouses = isJoint ? inputs.spouseRetirementContributions : 0;
    const preTax = rothApplies && inputs.isHighEarnerLastYear ? Math.min(yours, limits.retirementPreTax) : yours;
    const spousePreTax = rothApplies && isJoint && inputs.isSpouseHighEarnerLastYear
        ? Math.min(spouses, limits.spouseRetirementPreTax)
        : spouses;
    return { preTax, spousePreTax, roth: Math.max(0, yours - preTax) + Math.max(0, spouses - spousePreTax) };
}

const clamp = (value: number, max: number) => Math.min(Math.max(0, value), max);

/**
 * The values the calculation should use: inside the limits the form shows, with fields the
 * form hides for this filing status or coverage cleared. Hidden or out-of-date values never
 * count. The iPhone app stores the result; the web app keeps what was typed and calculates
 * from this, so switching back restores it.
 */
export function normalizeInputs(original: TaxInputs): TaxInputs {
    const i = { ...original };
    const isJoint = i.filingStatus === 'marriedJointly';
    if (!isJoint) {
        i.spouseWages = 0;
        i.spouseAgeGroup = 'under50';
        i.spouseRetirementContributions = 0;
        i.spouseIraContributions = 0;
        i.isSpouseNonDeductibleIRA = false;
        i.isSpouseHighEarnerLastYear = false;
        i.spouseFsaContributions = 0;
        i.spouseEducatorExpenses = 0;
    }
    // A separate return still asks about the spouse's plan: it sets the IRA deduction range
    if (!isJoint && i.filingStatus !== 'marriedSeparately') i.isSpouseCoveredByEmployerPlan = false;
    // The spouse 401(k) row only shows once the spouse is marked covered
    if (!i.isSpouseCoveredByEmployerPlan) i.spouseRetirementContributions = 0;
    if (i.hsaCoverageType === 'none') i.hsaContributions = 0;

    const limits = contributionLimits(i);
    i.retirementContributions = clamp(i.retirementContributions, limits.retirement);
    i.spouseRetirementContributions = clamp(i.spouseRetirementContributions, limits.spouseRetirement);
    i.iraContributions = clamp(i.iraContributions, limits.ira);
    i.spouseIraContributions = clamp(i.spouseIraContributions, limits.spouseIra);
    i.hsaContributions = clamp(i.hsaContributions, limits.hsa);
    i.fsaContributions = clamp(i.fsaContributions, limits.fsa);
    i.spouseFsaContributions = clamp(i.spouseFsaContributions, limits.fsa);
    i.educatorExpenses = clamp(i.educatorExpenses, limits.educator);
    i.spouseEducatorExpenses = clamp(i.spouseEducatorExpenses, limits.educator);
    i.studentLoanInterest = Math.max(0, i.studentLoanInterest);
    i.pensionIncome = Math.max(0, i.pensionIncome);
    i.socialSecurityBenefits = Math.max(0, i.socialSecurityBenefits);
    i.spouseWages = clamp(i.spouseWages, i.grossIncome);
    // Tips and overtime are part of wages, so together they can't exceed them
    i.qualifiedTips = clamp(i.qualifiedTips, i.grossIncome);
    i.qualifiedOvertime = clamp(i.qualifiedOvertime, i.grossIncome - i.qualifiedTips);
    if (i.state === 'none') i.isRenter = false;
    return i;
}
