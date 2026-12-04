// State income tax. California only for now; add a state by adding its data and a calculator here.
import type { FilingStatus, TaxYear } from './data';
import { ageFlags, type AgeGroup } from './limits';

export type StateCode = 'none' | 'CA';

export const STATES: { code: StateCode; name: string }[] = [
    { code: 'none', name: 'No state tax / not listed' },
    { code: 'CA', name: 'California' }
];

interface StateBracket {
    rate: number;
    /** Taxable income where this bracket starts */
    over: number;
    /** Tax on income below `over`, as FTB publishes it (each bracket's tax rounded to the cent) */
    base: number;
}

/**
 * California figures from FTB Tax News (October 2025 and October 2026 indexing
 * announcements), the 2025 Form 540 booklet, and EDD for SDI.
 */
export const CALIFORNIA_DATA = {
    2025: {
        brackets: {
            single: caBrackets([0, 11079, 26264, 41452, 57542, 72724, 371479, 445771, 742953]),
            marriedJointly: caBrackets([0, 22158, 52528, 82904, 115084, 145448, 742958, 891542, 1485906]),
            headOfHousehold: caBrackets([0, 22173, 52530, 67716, 83805, 98990, 505208, 606251, 1010417])
        },
        standardDeduction: { single: 5706, joint: 11412 },
        personalExemptionCredit: 153,
        dependentExemptionCredit: 475,
        // Exemption credits shrink by $6 per credit for each $2,500 ($1,250 MFS), or part, of federal AGI over these
        exemptionPhaseOut: { single: 252203, marriedJointly: 504411, headOfHousehold: 378310, marriedSeparately: 252203 },
        rentersCredit: { single: { amount: 60, agiLimit: 53994 }, joint: { amount: 120, agiLimit: 107988 } },
        sdiRate: 0.012
    },
    2026: {
        brackets: {
            single: caBrackets([0, 11456, 27157, 42861, 59498, 75197, 384109, 460927, 768213]),
            marriedJointly: caBrackets([0, 22912, 54314, 85722, 118996, 150394, 768218, 921854, 1536426]),
            headOfHousehold: caBrackets([0, 22927, 54316, 70018, 86654, 102356, 522385, 626864, 1044771])
        },
        standardDeduction: { single: 5900, joint: 11800 },
        personalExemptionCredit: 158,
        dependentExemptionCredit: 491,
        // FTB publishes these in late December. Until then: the 2025 amounts indexed by the
        // 3.4% California CPI, rounded, which is how FTB derives them (the 2025 amounts are the
        // 2024 ones × 1.030, rounded).
        exemptionPhaseOut: { single: 260778, marriedJointly: 521561, headOfHousehold: 391173, marriedSeparately: 260778 },
        rentersCredit: { single: { amount: 60, agiLimit: 55830 }, joint: { amount: 120, agiLimit: 111660 } },
        sdiRate: 0.013
    },
    // FTB indexes 2027 figures in fall 2027. Until then this repeats the 2026 figures
    // (flagged `provisional` so the UI can say so). SDI 1.4% is EDD's announced 2027 rate.
    2027: {
        provisional: true,
        brackets: {
            single: caBrackets([0, 11456, 27157, 42861, 59498, 75197, 384109, 460927, 768213]),
            marriedJointly: caBrackets([0, 22912, 54314, 85722, 118996, 150394, 768218, 921854, 1536426]),
            headOfHousehold: caBrackets([0, 22927, 54316, 70018, 86654, 102356, 522385, 626864, 1044771])
        },
        standardDeduction: { single: 5900, joint: 11800 },
        personalExemptionCredit: 158,
        dependentExemptionCredit: 491,
        exemptionPhaseOut: { single: 260778, marriedJointly: 521561, headOfHousehold: 391173, marriedSeparately: 260778 },
        rentersCredit: { single: { amount: 60, agiLimit: 55830 }, joint: { amount: 120, agiLimit: 111660 } },
        sdiRate: 0.014
    }
} satisfies Record<TaxYear, unknown>;

/** True when a year's California figures are carried forward because FTB hasn't published them yet */
export function isCaliforniaProvisional(year: TaxYear): boolean {
    return 'provisional' in CALIFORNIA_DATA[year] && CALIFORNIA_DATA[year].provisional === true;
}

/** Behavioral Health Services Tax: 1% of taxable income over $1 million, any filing status */
const CA_BEHAVIORAL_HEALTH = { rate: 0.01, threshold: 1000000 };

function caBrackets(starts: number[]): StateBracket[] {
    const rates = [0.01, 0.02, 0.04, 0.06, 0.08, 0.093, 0.103, 0.113, 0.123];
    let base = 0;
    return starts.map((over, i) => {
        if (i > 0) base += Math.round((over - starts[i - 1]) * rates[i - 1] * 100) / 100;
        return { over, rate: rates[i], base };
    });
}

/** Schedule X/Y/Z: the bracket's published base plus its rate on the income above where it starts */
function bracketTax(taxable: number, brackets: StateBracket[]): { tax: number; rate: number } {
    let b = brackets[0];
    for (const candidate of brackets) if (taxable > candidate.over) b = candidate;
    return { tax: b.base + Math.max(0, taxable - b.over) * b.rate, rate: b.rate };
}

/**
 * California's tax table (Form 540, taxable income up to $100,000) has $100 rows:
 * $1–$50, $51–$150, …, $99,951–$100,000. Each row's tax is the rate-schedule tax on
 * the row's midpoint rounded down to a whole dollar, rounded to whole dollars. This
 * reproduces every entry of FTB's published 2025 table.
 */
const CA_TAX_TABLE_LIMIT = 100000;
function caTaxTableIncome(taxable: number): number {
    const x = Math.round(taxable); // the return uses whole dollars
    if (x <= 0) return 0;
    if (x <= 50) return 25;
    const lo = Math.floor((x - 51) / 100) * 100 + 51;
    const hi = Math.min(lo + 99, CA_TAX_TABLE_LIMIT);
    return Math.floor((lo + hi) / 2);
}

/** California rate-schedule tax (Schedules X, Y, Z) on a taxable income, before credits */
export function californiaScheduleTax(year: TaxYear, filingStatus: FilingStatus, taxable: number): number {
    const b = CALIFORNIA_DATA[year].brackets;
    const brackets = filingStatus === 'marriedJointly' ? b.marriedJointly
        : filingStatus === 'headOfHousehold' ? b.headOfHousehold : b.single;
    return bracketTax(taxable, brackets).tax;
}

/**
 * How much California taxable income falls in each Schedule X/Y/Z bracket, up to the one it
 * ends in. Uses the rate schedule, so below $100,000 the total can differ by a dollar or two
 * from the tax-table amount the return uses. Same shape as calculateTaxBracketBreakdown.
 */
export function californiaBracketBreakdown(year: TaxYear, filingStatus: FilingStatus, taxable: number) {
    const b = CALIFORNIA_DATA[year].brackets;
    const brackets = filingStatus === 'marriedJointly' ? b.marriedJointly
        : filingStatus === 'headOfHousehold' ? b.headOfHousehold : b.single;
    const breakdown: { rate: number; ratePercent: number; min: number; max: number; incomeInBracket: number; taxInBracket: number; isActive: boolean }[] = [];
    for (let i = 0; i < brackets.length; i++) {
        const { over, rate } = brackets[i];
        if (taxable <= over && breakdown.length > 0) break;
        const top = i + 1 < brackets.length ? brackets[i + 1].over : Infinity;
        const isActive = taxable <= top;
        const incomeInBracket = Math.max(0, Math.min(taxable, top) - over);
        breakdown.push({
            rate,
            ratePercent: Math.round(rate * 100),
            min: over === 0 ? 0 : over + 1,
            max: top === Infinity ? 999999999 : top,
            incomeInBracket,
            taxInBracket: incomeInBracket * rate,
            isActive
        });
        if (isActive) break;
    }
    return breakdown;
}

export interface StateTaxInputs {
    state: StateCode;
    year: TaxYear;
    filingStatus: FilingStatus;
    ageGroup: AgeGroup;
    spouseAgeGroup: AgeGroup;
    numChildren: number;
    numOtherDependents: number;
    hsaContributions: number;
    educatorExpenses: number;
    /** Joint returns only */
    spouseEducatorExpenses: number;
    isRenter: boolean;
}

export interface StateTaxResult {
    state: StateCode;
    /** State AGI: federal AGI plus items the state doesn't allow, less Social Security */
    stateAgi: number;
    standardDeduction: number;
    taxableIncome: number;
    taxBeforeCredits: number;
    exemptionCredits: number;
    rentersCredit: number;
    /** California Behavioral Health Services Tax (1% over $1M) */
    surtax: number;
    /** State income tax after credits */
    incomeTax: number;
    /** Employee disability insurance (California SDI) on wages */
    disabilityInsurance: number;
    marginalRate: number;
}

/**
 * California resident income tax (Form 540), using the standard deduction.
 * Starts from federal AGI, adds back what California doesn't allow (HSA
 * contributions, educator expenses) and takes out the Social Security in it, which
 * California doesn't tax (pensions it does). California has no tips, overtime, car
 * loan, or senior deduction. CalEITC and the Young Child Tax Credit aren't modeled.
 * Up to $100,000 of taxable income the tax comes from FTB's tax table (whole
 * dollars); above that, from the rate schedule.
 */
export function calculateStateTax(
    inputs: StateTaxInputs,
    federalAgi: number,
    payrollWages: number,
    /** The Social Security included in federal AGI */
    taxableSocialSecurity = 0
): StateTaxResult | null {
    if (inputs.state !== 'CA') return null;

    const ca = CALIFORNIA_DATA[inputs.year];
    const status = inputs.filingStatus;
    const isJoint = status === 'marriedJointly';
    const usesJointAmounts = isJoint || status === 'headOfHousehold';

    const educatorExpenses = inputs.educatorExpenses + (isJoint ? inputs.spouseEducatorExpenses : 0);
    const stateAgi = federalAgi + inputs.hsaContributions + educatorExpenses - taxableSocialSecurity;
    const standardDeduction = usesJointAmounts ? ca.standardDeduction.joint : ca.standardDeduction.single;
    const taxableIncome = Math.max(0, stateAgi - standardDeduction);

    const brackets =
        status === 'marriedJointly' ? ca.brackets.marriedJointly
            : status === 'headOfHousehold' ? ca.brackets.headOfHousehold
                : ca.brackets.single;
    const { rate } = bracketTax(taxableIncome, brackets);
    const taxBeforeCredits = Math.round(taxableIncome) <= CA_TAX_TABLE_LIMIT
        ? Math.round(bracketTax(caTaxTableIncome(taxableIncome), brackets).tax)
        : bracketTax(taxableIncome, brackets).tax;

    // Form 540 lines 7–10: one personal credit each (two on a joint return), one more per
    // person 65+, and one per dependent. The AGI Limitation Worksheet uses federal AGI.
    const personalCount =
        (isJoint ? 2 : 1) + (ageFlags(inputs.ageGroup).isAge65Plus ? 1 : 0) +
        (isJoint && ageFlags(inputs.spouseAgeGroup).isAge65Plus ? 1 : 0);
    const dependentCount = Math.max(0, inputs.numChildren) + Math.max(0, inputs.numOtherDependents);
    const step = status === 'marriedSeparately' ? 1250 : 2500;
    const over = Math.max(0, federalAgi - ca.exemptionPhaseOut[status]);
    const reductionPerCredit = 6 * Math.ceil(over / step);
    const personalCredits = Math.max(0, personalCount * (ca.personalExemptionCredit - reductionPerCredit));
    const dependentCredits = Math.max(0, dependentCount * (ca.dependentExemptionCredit - reductionPerCredit));
    const exemptionCredits = Math.min(taxBeforeCredits, personalCredits + dependentCredits);

    // Nonrenter's credit: renters of their California home, under the AGI limit
    const renters = usesJointAmounts ? ca.rentersCredit.joint : ca.rentersCredit.single;
    const rentersCredit = inputs.isRenter && stateAgi <= renters.agiLimit
        ? Math.min(renters.amount, taxBeforeCredits - exemptionCredits)
        : 0;

    const surtax = CA_BEHAVIORAL_HEALTH.rate * Math.max(0, taxableIncome - CA_BEHAVIORAL_HEALTH.threshold);
    const incomeTax = taxBeforeCredits - exemptionCredits - rentersCredit + surtax;

    return {
        state: 'CA',
        stateAgi,
        standardDeduction,
        taxableIncome,
        taxBeforeCredits,
        exemptionCredits,
        rentersCredit,
        surtax,
        incomeTax,
        // SDI covers the same wages as Social Security (401(k) included, cafeteria plan excluded), with no cap
        disabilityInsurance: ca.sdiRate * payrollWages,
        marginalRate: (rate + (taxableIncome > CA_BEHAVIORAL_HEALTH.threshold ? CA_BEHAVIORAL_HEALTH.rate : 0)) * 100
    };
}
