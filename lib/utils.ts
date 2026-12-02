import { TAX_YEAR_DATA, type TaxYear, type FilingStatus } from './data';

/**
 * Get available tax years
 */
export function getAvailableYears(): number[] {
    return Object.keys(TAX_YEAR_DATA).map(Number).sort((a, b) => b - a);
}

/**
 * Get tax year data for a specific year
 */
export function getTaxYearData(year: TaxYear) {
    return TAX_YEAR_DATA[year];
}

/**
 * Get current/default tax year (defaults to 2026)
 */
export function getCurrentTaxYear(): TaxYear {
    return 2026 as TaxYear;
}

/**
 * Calculate standard deduction based on filing status, age, and year.
 * The additional 65+ amount applies per qualifying person: a spouse counts
 * only on a joint return.
 */
export function calculateStandardDeduction(
    filingStatus: FilingStatus,
    isAge65Plus: boolean,
    year: TaxYear,
    isSpouseAge65Plus = false
): number {
    const yearData = getTaxYearData(year);
    let deduction = yearData.standardDeductions[filingStatus];
    const extra = yearData.age65PlusDeductions[filingStatus];

    if (isAge65Plus) deduction += extra;
    if (filingStatus === 'marriedJointly' && isSpouseAge65Plus) deduction += extra;

    return deduction;
}

/**
 * Income after payroll pre-tax items and educator expenses, before the IRA and
 * student loan interest deductions. This is the MAGI used for Traditional IRA
 * deductibility and Roth eligibility.
 */
export function calculateMAGI(
    grossIncome: number,
    retirementContributions: number,
    hsaContributions: number,
    healthInsurancePremiums: number,
    fsaContributions: number,
    educatorExpenses: number
): number {
    return Math.max(
        0,
        grossIncome - retirementContributions - hsaContributions -
            healthInsurancePremiums - fsaContributions - educatorExpenses
    );
}

/**
 * Find the applicable tax bracket for given taxable income
 */
export function findTaxBracket(taxableIncome: number, filingStatus: FilingStatus, year: TaxYear) {
    const yearData = getTaxYearData(year);
    const brackets = yearData.brackets[filingStatus];
    
    // Match on the upper bound only: bracket mins are whole dollars, so fractional
    // incomes (e.g. 11,925.50) would otherwise fall between brackets.
    for (const bracket of brackets) {
        if (taxableIncome <= bracket.max) {
            return bracket;
        }
    }
    
    return brackets[brackets.length - 1];
}

/**
 * Format currency
 */
export function formatCurrency(amount: number): string {
    return new Intl.NumberFormat('en-US', {
        style: 'currency',
        currency: 'USD',
        minimumFractionDigits: 2,
        maximumFractionDigits: 2
    }).format(amount);
}

/**
 * Format currency (no decimals)
 */
export function formatMoney(amount: number): string {
    return new Intl.NumberFormat('en-US', {
        style: 'currency',
        currency: 'USD',
        maximumFractionDigits: 0
    }).format(amount);
}

/**
 * Format percentage
 */
export function formatPercentage(rate: number): string {
    return `${rate.toFixed(1)}%`;
}

/**
 * Get bracket information including name/description
 */
export function getBracketInfo(bracket: { rate: number }) {
    const ratePercent = Math.round(bracket.rate * 100);
    const rateNames: Record<number, string> = {
        10: '10%',
        12: '12%',
        22: '22%',
        24: '24%',
        32: '32%',
        35: '35%',
        37: '37%'
    };
    return {
        rate: bracket.rate,
        ratePercent: ratePercent,
        rateName: rateNames[ratePercent] || `${ratePercent}%`,
    };
}


export interface TaxBracketBreakdown {
    rate: number;
    ratePercent: number;
    min: number;
    max: number;
    incomeInBracket: number;
    taxInBracket: number;
    isActive: boolean;
}

/**
 * Calculate tax bracket breakdown showing how much income is taxed at each rate.
 * Each bracket starts where the previous one ends (bracket.min is the display
 * value and is $1 higher, which would drop a dollar per bracket).
 */
export function calculateTaxBracketBreakdown(
    taxableIncome: number,
    filingStatus: FilingStatus,
    year: TaxYear
): TaxBracketBreakdown[] {
    const brackets = getTaxYearData(year).brackets[filingStatus];
    const breakdown: TaxBracketBreakdown[] = [];
    let lower = 0;

    for (const bracket of brackets) {
        if (taxableIncome <= lower && breakdown.length > 0) break;

        const isActive = taxableIncome <= bracket.max;
        const incomeInBracket = Math.max(0, Math.min(taxableIncome, bracket.max) - lower);

        breakdown.push({
            rate: bracket.rate,
            ratePercent: Math.round(bracket.rate * 100),
            min: bracket.min,
            max: bracket.max === Infinity ? 999999999 : bracket.max,
            incomeInBracket,
            taxInBracket: incomeInBracket * bracket.rate,
            isActive
        });

        if (isActive) break;
        lower = bracket.max;
    }

    return breakdown;
}

export interface BracketPosition {
    ratePercent: number;
    /** Taxable income where this bracket starts (the previous bracket's top) */
    lower: number;
    /** Top of this bracket, or null for the open-ended top bracket */
    upper: number | null;
    /** Taxable income already in this bracket */
    into: number;
    /** Taxable income left before the next bracket, or null in the top bracket */
    until: number | null;
    nextRatePercent: number | null;
    previousRatePercent: number | null;
    /** 0–1, how far through the bracket (0 in the top bracket) */
    progress: number;
}

/**
 * Where taxable income sits inside its bracket. Used for the bracket meter and
 * for the contribution slider's "lower bracket" stop: lowering taxable income
 * by `into` lands it at the top of the previous bracket.
 */
export function bracketPosition(taxableIncome: number, filingStatus: FilingStatus, year: TaxYear): BracketPosition {
    const brackets = getTaxYearData(year).brackets[filingStatus];
    const taxable = Math.max(0, taxableIncome);
    let lower = 0;
    for (let i = 0; i < brackets.length; i++) {
        const b = brackets[i];
        if (taxable <= b.max || i === brackets.length - 1) {
            const upper = b.max === Infinity ? null : b.max;
            return {
                ratePercent: Math.round(b.rate * 100),
                lower,
                upper,
                into: taxable - lower,
                until: upper === null ? null : upper - taxable,
                nextRatePercent: i + 1 < brackets.length ? Math.round(brackets[i + 1].rate * 100) : null,
                previousRatePercent: i > 0 ? Math.round(brackets[i - 1].rate * 100) : null,
                progress: upper === null ? 0 : (taxable - lower) / (upper - lower),
            };
        }
        lower = b.max;
    }
    throw new Error('unreachable');
}
