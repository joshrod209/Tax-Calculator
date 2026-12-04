import { type TaxYear, type FilingStatus } from './data';
import {
    getTaxYearData,
    calculateStandardDeduction,
    findTaxBracket,
    getBracketInfo
} from './utils';
import { calculateTraditionalIRADeductible, type IRADeductionInfo } from './ira-calculations';
import { calculateStateTax, type StateCode, type StateTaxResult } from './state-tax';
import {
    ageFlags,
    contributionLimits,
    isCoveredByPlan,
    isSpouseCoveredByPlan,
    retirementSplit,
    type AgeGroup,
    type RetirementSplit
} from './limits';

export interface TaxInputs {
    year: TaxYear;
    filingStatus: FilingStatus;
    /** Total wages for the return (both spouses on a joint return) */
    grossIncome: number;
    /** Joint returns: the part of grossIncome your spouse earns (each worker has their own Social Security wage base) */
    spouseWages: number;
    /**
     * Taxable pensions, annuities and traditional IRA/401(k) withdrawals (both spouses on a
     * joint return). Taxed as income, but not wages: no payroll tax or SDI, and not compensation
     * for an IRA or earned income for the child credit.
     */
    pensionIncome: number;
    /** Social Security benefits for the year, SSA-1099 box 5 (both spouses on a joint return) */
    socialSecurityBenefits: number;
    /** Age on December 31 of the tax year */
    ageGroup: AgeGroup;
    /** Spouse's age on December 31; joint returns only */
    spouseAgeGroup: AgeGroup;
    /** Qualifying children under 17 (Child Tax Credit) */
    numChildren: number;
    /** Other dependents (Credit for Other Dependents) */
    numOtherDependents: number;
    /** 401(k)/403(b) deferrals, pre-tax unless a catch-up has to be Roth (see isHighEarnerLastYear) */
    retirementContributions: number;
    /** Spouse's 401(k)/403(b); joint returns only */
    spouseRetirementContributions: number;
    /**
     * Pay from this employer last year was over the Roth catch-up threshold ($150,000 for
     * 2026), so any 401(k) catch-up has to go in as Roth and doesn't lower taxable income
     */
    isHighEarnerLastYear: boolean;
    isSpouseHighEarnerLastYear: boolean;
    iraContributions: number;
    spouseIraContributions: number;
    /** User marked their Traditional IRA contribution as non-deductible (e.g. backdoor Roth) */
    isNonDeductibleIRA: boolean;
    isSpouseNonDeductibleIRA: boolean;
    hsaCoverageType: 'none' | 'selfOnly' | 'family';
    hsaContributions: number;
    healthInsurancePremiums: number;
    /** Health FSA through your employer */
    fsaContributions: number;
    /** Spouse's health FSA through their own employer (each has their own limit); joint returns only */
    spouseFsaContributions: number;
    studentLoanInterest: number;
    educatorExpenses: number;
    /** Spouse's own educator expenses ($300 limit each); joint returns only */
    spouseEducatorExpenses: number;
    /** The workplace plan switch. Making 401(k) deferrals counts as coverage either way (see isCoveredByPlan). */
    isCoveredByEmployerPlan: boolean;
    isSpouseCoveredByEmployerPlan: boolean;
    /** Tips from a tipped occupation, already included in grossIncome */
    qualifiedTips: number;
    /** The extra "half" of time-and-a-half overtime pay, already included in grossIncome */
    qualifiedOvertime: number;
    /** Interest on a loan for a new, US-assembled personal vehicle taken out after 2024 */
    carLoanInterest: number;
    /** Cash gifts to charity (deductible without itemizing from 2026) */
    charitableDonations: number;
    state: StateCode;
    /** Rents their home in the state (California renter's credit) */
    isRenter: boolean;
}

export interface PotentialSavings {
    additional401k: number;
    additionalIRA: number;
    totalAdditional: number;
    taxSavings: number;
    marginalRate: number;
    newMarginalRate: number;
    currentTaxableIncome: number;
    newTaxableIncome: number;
}

interface TaxCore {
    magi: number;
    agi: number;
    /** The part of Social Security benefits in AGI (up to 85%) */
    taxableSocialSecurity: number;
    /** Traditional IRA deduction actually taken (you + spouse) */
    iraDeduction: number;
    iraDeductionInfo: IRADeductionInfo;
    spouseIraDeductionInfo: IRADeductionInfo | null;
    studentLoanDeduction: number;
    standardDeduction: number;
    seniorDeduction: number;
    tipsDeduction: number;
    overtimeDeduction: number;
    carLoanInterestDeduction: number;
    charitableDeduction: number;
    taxableIncome: number;
    taxBeforeCredits: number;
    /** Non-refundable Child Tax Credit + Credit for Other Dependents actually used */
    dependentCredit: number;
    /** Income tax after non-refundable credits (never below zero) */
    taxObligation: number;
    /** Refundable part of the Child Tax Credit (Additional Child Tax Credit) */
    refundableChildCredit: number;
    /** taxObligation minus refundable credits; negative means a refund */
    netIncomeTax: number;
    marginalRate: number;
    bracket: ReturnType<typeof findTaxBracket>;
}

export interface TaxCalculationResult extends Omit<TaxCore, 'bracket'> {
    /** Wages */
    grossIncome: number;
    pensionIncome: number;
    socialSecurityBenefits: number;
    /** Wages, pensions and all Social Security benefits, taxable or not */
    totalIncome: number;
    retirementContributions: number;
    spouseRetirementContributions: number;
    iraContributions: number;
    spouseIraContributions: number;
    hsaContributions: number;
    healthInsurancePremiums: number;
    fsaContributions: number;
    studentLoanInterest: number;
    educatorExpenses: number;
    /** Above-the-line deductions actually allowed (pre-tax 401(k), deductible IRA amounts, phased student loan interest) */
    totalDeductions: number;
    /** 401(k) catch-up that has to go in as Roth: in totalContributions, not in totalDeductions */
    rothCatchUpContributions: number;
    /** Cash set aside from pay: retirement, IRA, HSA, premiums, FSA */
    totalContributions: number;
    /** Income tax rate after all credits, as % of total income */
    effectiveRate: number;
    /** Wages subject to payroll tax: gross minus cafeteria-plan items (HSA, premiums, FSA); 401(k) is still taxed */
    payrollWages: number;
    socialSecurityTax: number;
    /** Medicare including the 0.9% Additional Medicare Tax */
    medicareTax: number;
    payrollTax: number;
    /** State income tax details, or null when no state is selected */
    stateTax: StateTaxResult | null;
    stateIncomeTax: number;
    /** State payroll tax withheld from wages (California SDI) */
    statePayrollTax: number;
    /** Total income − federal and state income tax − payroll taxes − money set aside (retirement, IRA, HSA, premiums, FSA) */
    takeHomePay: number;
    bracketInfo: ReturnType<typeof getBracketInfo>;
    year: TaxYear;
    potentialSavings401k: PotentialSavings | null;
    potentialSavingsIRA: PotentialSavings | null;
    potentialSavingsMax401k: PotentialSavings | null;
    potentialSavingsMaxIRA: PotentialSavings | null;
    maxAdditional401k: number;
    maxAdditionalIRA: number;
    maxAdditionalSpouseIRA: number;
    retirementLimit: number;
    iraLimit: number;
}

export interface PayrollTax {
    payrollWages: number;
    socialSecurityTax: number;
    medicareTax: number;
    payrollTax: number;
}

/**
 * Employee share of Social Security and Medicare on wages. Cafeteria-plan items
 * (HSA through payroll, health premiums, health FSA) are exempt; 401(k)
 * deferrals are not. On a joint return the Social Security wage base applies to
 * each spouse's wages, and Additional Medicare Tax to their combined wages.
 */
export function calculatePayrollTax(inputs: TaxInputs): PayrollTax {
    const p = getTaxYearData(inputs.year).payroll;
    const isJoint = inputs.filingStatus === 'marriedJointly';
    const spouseFsa = isJoint ? inputs.spouseFsaContributions : 0;
    const exempt = inputs.hsaContributions + inputs.healthInsurancePremiums + inputs.fsaContributions + spouseFsa;
    const payrollWages = Math.max(0, inputs.grossIncome - exempt);
    // The spouse's own FSA comes out of the spouse's pay
    const spouseWages = isJoint ? Math.min(Math.max(0, inputs.spouseWages - spouseFsa), payrollWages) : 0;
    const yourWages = payrollWages - spouseWages;

    const socialSecurityTax =
        p.socialSecurityRate * (Math.min(yourWages, p.socialSecurityWageBase) + Math.min(spouseWages, p.socialSecurityWageBase));
    const threshold = p.additionalMedicareThreshold[inputs.filingStatus];
    const medicareTax =
        p.medicareRate * payrollWages + p.additionalMedicareRate * Math.max(0, payrollWages - threshold);

    return { payrollWages, socialSecurityTax, medicareTax, payrollTax: socialSecurityTax + medicareTax };
}

/** Health FSA on the return: yours, plus your spouse's on a joint return */
function totalFsa(inputs: TaxInputs): number {
    return inputs.fsaContributions + (inputs.filingStatus === 'marriedJointly' ? inputs.spouseFsaContributions : 0);
}

/** Educator expenses on the return: yours, plus your spouse's on a joint return */
function totalEducatorExpenses(inputs: TaxInputs): number {
    return inputs.educatorExpenses + (inputs.filingStatus === 'marriedJointly' ? inputs.spouseEducatorExpenses : 0);
}

/** Wages less pre-tax 401(k) and cafeteria-plan items (W-2 box 1) */
function taxableWages(inputs: TaxInputs, retirement: RetirementSplit): number {
    return Math.max(0, inputs.grossIncome - (retirement.preTax + retirement.spousePreTax) - inputs.hsaContributions -
        inputs.healthInsurancePremiums - totalFsa(inputs));
}

/**
 * Taxable compensation for IRA purposes: wages less pre-tax payroll deductions. Pensions and
 * Social Security don't count.
 */
export function iraCompensation(inputs: TaxInputs): number {
    return taxableWages(inputs, retirementSplit(inputs));
}

/**
 * The part of Social Security benefits that's taxable (IRC §86, the Form 1040 Social Security
 * Benefits Worksheet). `otherIncome` is income other than the benefits less adjustments, not
 * counting the student loan interest deduction. Up to 50% of benefits is taxed once half the
 * benefits plus other income passes $25,000 ($32,000 joint), and up to 85% past $34,000
 * ($44,000 joint). These amounts aren't indexed. Married filing separately assumes the couple
 * lived together at some point in the year, which leaves no base amount.
 */
export function taxableSocialSecurity(benefits: number, otherIncome: number, filingStatus: FilingStatus): number {
    if (benefits <= 0) return 0;
    const separate = filingStatus === 'marriedSeparately';
    const isJoint = filingStatus === 'marriedJointly';
    const base = separate ? 0 : isJoint ? 32000 : 25000;
    const tier = separate ? 0 : isJoint ? 12000 : 9000;
    const half = benefits / 2;
    const over = Math.max(0, half + otherIncome - base);
    const atHalf = Math.min(half, Math.min(over, tier) / 2);
    return Math.min(atHalf + 0.85 * Math.max(0, over - tier), 0.85 * benefits);
}

/** Linear phase-out: 1 below start, 0 at or above end */
function phaseOutFraction(income: number, start: number, end: number): number {
    if (income <= start) return 1;
    if (income >= end) return 0;
    return (end - income) / (end - start);
}

/**
 * Compute the full federal income tax picture for a set of inputs.
 */
function computeTax(inputs: TaxInputs): TaxCore {
    const { filingStatus, year } = inputs;
    const yearData = getTaxYearData(year);
    const isJoint = filingStatus === 'marriedJointly';
    const you = ageFlags(inputs.ageGroup);
    const spouse = ageFlags(inputs.spouseAgeGroup);
    // Catch-ups that have to be Roth don't lower taxable income
    const retirement = retirementSplit(inputs);
    const educatorExpenses = totalEducatorExpenses(inputs);
    const benefits = inputs.socialSecurityBenefits;

    // Wages after pre-tax payroll deductions: the compensation IRA contributions are limited
    // to, and the earned income for the refundable child credit. Pensions are neither.
    const wages = taxableWages(inputs, retirement);
    // Income other than Social Security, before the IRA and student loan deductions
    const incomeBeforeBenefits = wages + inputs.pensionIncome - educatorExpenses;

    // MAGI for IRA deductibility / Roth: before the IRA and student loan deductions, with
    // Social Security taxed as if there were no IRA deduction (Pub 590-A, Appendix B)
    const magi = Math.max(0, incomeBeforeBenefits + taxableSocialSecurity(benefits, incomeBeforeBenefits, filingStatus));

    // IRA contributions are limited to taxable compensation; on a joint return the couple shares it
    const compensation = wages;
    const yourIraBasis = Math.min(inputs.iraContributions, compensation);
    const spouseIraBasis = Math.min(inputs.spouseIraContributions, Math.max(0, compensation - inputs.iraContributions));

    // 401(k) deferrals count as workplace plan coverage even with the switch off
    const youCovered = isCoveredByPlan(inputs);
    const spouseCovered = isSpouseCoveredByPlan(inputs);
    const iraDeductionInfo = calculateTraditionalIRADeductible(
        magi,
        filingStatus,
        youCovered,
        spouseCovered,
        yourIraBasis,
        year,
        you.isAge50Plus
    );

    let spouseIraDeductionInfo: IRADeductionInfo | null = null;
    if (isJoint && inputs.spouseIraContributions > 0) {
        spouseIraDeductionInfo = calculateTraditionalIRADeductible(
            magi,
            filingStatus,
            spouseCovered,
            youCovered,
            spouseIraBasis,
            year,
            spouse.isAge50Plus
        );
    }
    // A contribution the user marked non-deductible is never deducted, whatever the limits allow
    const yourIraDeduction = inputs.isNonDeductibleIRA ? 0 : iraDeductionInfo.deductibleAmount;
    const spouseIraDeduction = inputs.isSpouseNonDeductibleIRA ? 0 : (spouseIraDeductionInfo?.deductibleAmount ?? 0);
    const iraDeduction = yourIraDeduction + spouseIraDeduction;

    // The IRA deduction lowers the income that decides how much Social Security is taxed;
    // the student loan deduction doesn't (worksheet line 6)
    const taxableBenefits = taxableSocialSecurity(benefits, incomeBeforeBenefits - iraDeduction, filingStatus);
    const agiBeforeStudentLoan = incomeBeforeBenefits + taxableBenefits - iraDeduction;

    // Student loan interest: capped, phased out on AGI before this deduction,
    // and not allowed for married filing separately
    let studentLoanDeduction = 0;
    if (filingStatus !== 'marriedSeparately' && inputs.studentLoanInterest > 0) {
        const range = isJoint ? yearData.studentLoanPhaseOut.joint : yearData.studentLoanPhaseOut.other;
        const capped = Math.min(inputs.studentLoanInterest, yearData.studentLoanInterestLimit);
        const fraction = phaseOutFraction(agiBeforeStudentLoan, range.phaseOutStart, range.phaseOutEnd);
        studentLoanDeduction = Math.round(capped * fraction * 100) / 100;
    }

    const agi = Math.max(0, agiBeforeStudentLoan - studentLoanDeduction);

    const standardDeduction = calculateStandardDeduction(
        filingStatus,
        you.isAge65Plus,
        year,
        spouse.isAge65Plus
    );

    // Senior deduction: $6,000 per qualifying person, each reduced by 6% of MAGI
    // over the threshold. Married couples must file jointly to claim it.
    let seniorDeduction = 0;
    if (filingStatus !== 'marriedSeparately') {
        const qualifying = (you.isAge65Plus ? 1 : 0) + (isJoint && spouse.isAge65Plus ? 1 : 0);
        const senior = yearData.seniorDeduction;
        const threshold = isJoint ? senior.joint : senior.other;
        const perPerson = Math.max(0, senior.amount - senior.phaseOutRate * Math.max(0, agi - threshold));
        seniorDeduction = qualifying * perPerson;
    }

    // Schedule 1-A deductions for tips, overtime and car loan interest; MAGI here is AGI
    const overBy = (threshold: number) => Math.max(0, agi - threshold) / 1000;
    let tipsDeduction = 0;
    let overtimeDeduction = 0;
    if (filingStatus !== 'marriedSeparately') {
        const tips = yearData.tipsDeduction;
        tipsDeduction = Math.max(0, Math.min(Math.max(0, inputs.qualifiedTips), tips.max) -
            tips.reductionPer1000 * Math.floor(overBy(isJoint ? tips.joint : tips.other)));
        const ot = yearData.overtimeDeduction;
        overtimeDeduction = Math.max(0, Math.min(Math.max(0, inputs.qualifiedOvertime), isJoint ? ot.maxJoint : ot.maxOther) -
            ot.reductionPer1000 * Math.floor(overBy(isJoint ? ot.joint : ot.other)));
    }
    const car = yearData.carLoanInterestDeduction;
    const carLoanInterestDeduction = Math.max(0, Math.min(Math.max(0, inputs.carLoanInterest), car.max) -
        car.reductionPer1000 * Math.ceil(overBy(isJoint ? car.joint : car.other)));
    const charitableDeduction = Math.min(
        Math.max(0, inputs.charitableDonations),
        isJoint ? yearData.charitableDeduction.joint : yearData.charitableDeduction.other
    );

    const taxableIncome = Math.max(0, agi - standardDeduction - seniorDeduction - tipsDeduction -
        overtimeDeduction - carLoanInterestDeduction - charitableDeduction);
    const bracket = findTaxBracket(taxableIncome, filingStatus, year);
    const taxBeforeCredits = Math.max(0, bracket.formula(taxableIncome));

    // Child Tax Credit + Credit for Other Dependents, reduced by $50 per $1,000
    // (or fraction) of MAGI over the threshold. Only the non-refundable portion
    // is modeled, so the credit can't take tax below zero.
    const creditThreshold = isJoint ? yearData.childCreditPhaseOut.joint : yearData.childCreditPhaseOut.other;
    const grossCredit =
        Math.max(0, inputs.numChildren) * yearData.childTaxCredit +
        Math.max(0, inputs.numOtherDependents) * yearData.otherDependentCredit;
    const creditReduction = 50 * Math.ceil(Math.max(0, agi - creditThreshold) / 1000);
    const allowedCredit = Math.max(0, grossCredit - creditReduction);
    const dependentCredit = Math.min(allowedCredit, taxBeforeCredits);

    // Refundable part (Schedule 8812): the unused credit, capped per child and at
    // 15% of earned income over $2,500. Earned income is taxable wages (pay after
    // 401(k) and cafeteria-plan deductions). The 3+ children alternative needs the
    // Earned Income Credit, which isn't modeled, so only the 15% method is used.
    const refundable = yearData.refundableChildCredit;
    const earnedIncome = wages;
    const refundableChildCredit = Math.max(0, Math.min(
        allowedCredit - dependentCredit,
        Math.max(0, inputs.numChildren) * refundable.maxPerChild,
        refundable.rate * Math.max(0, earnedIncome - refundable.earnedIncomeThreshold)
    ));
    const taxObligation = taxBeforeCredits - dependentCredit;

    return {
        magi,
        agi,
        taxableSocialSecurity: taxableBenefits,
        iraDeduction,
        iraDeductionInfo,
        spouseIraDeductionInfo,
        studentLoanDeduction,
        standardDeduction,
        seniorDeduction,
        tipsDeduction,
        overtimeDeduction,
        carLoanInterestDeduction,
        charitableDeduction,
        taxableIncome,
        taxBeforeCredits,
        dependentCredit,
        taxObligation,
        refundableChildCredit,
        netIncomeTax: taxObligation - refundableChildCredit,
        marginalRate: bracket.rate * 100,
        bracket
    };
}

/** Federal plus state income tax for a set of inputs */
function totalIncomeTax(inputs: TaxInputs, core: TaxCore): number {
    return core.netIncomeTax + (stateTaxFor(inputs, core)?.incomeTax ?? 0);
}

function stateTaxFor(inputs: TaxInputs, core: TaxCore): StateTaxResult | null {
    return calculateStateTax(inputs, core.agi, calculatePayrollTax(inputs).payrollWages, core.taxableSocialSecurity);
}

/**
 * Tax saved by adding pre-tax contributions, found by recomputing the whole
 * return (federal and state), so IRA deductibility, phase-outs and credits are
 * all reflected.
 */
export function estimateTaxSavings(
    inputs: TaxInputs,
    additional401k: number,
    additionalIRA: number,
    additionalSpouseIRA = 0
): PotentialSavings {
    const changedInputs = {
        ...inputs,
        retirementContributions: inputs.retirementContributions + additional401k,
        iraContributions: inputs.iraContributions + additionalIRA,
        spouseIraContributions: inputs.spouseIraContributions + additionalSpouseIRA
    };
    const base = computeTax(inputs);
    const changed = computeTax(changedInputs);

    return {
        additional401k,
        additionalIRA: additionalIRA + additionalSpouseIRA,
        totalAdditional: additional401k + additionalIRA + additionalSpouseIRA,
        taxSavings: Math.max(0, totalIncomeTax(inputs, base) - totalIncomeTax(changedInputs, changed)),
        marginalRate: base.marginalRate,
        newMarginalRate: changed.marginalRate,
        currentTaxableIncome: base.taxableIncome,
        newTaxableIncome: changed.taxableIncome
    };
}

/**
 * Calculate federal tax obligation
 */
export function calculateTax(inputs: TaxInputs): TaxCalculationResult {
    const { filingStatus, year } = inputs;
    const isJoint = filingStatus === 'marriedJointly';
    const { bracket, ...core } = computeTax(inputs);

    const spouseIraContributions = isJoint ? inputs.spouseIraContributions : 0;
    const spouseRetirementContributions = isJoint ? inputs.spouseRetirementContributions : 0;
    const retirement = retirementSplit(inputs);
    const fsa = totalFsa(inputs);

    const totalDeductions =
        retirement.preTax +
        retirement.spousePreTax +
        core.iraDeduction +
        inputs.hsaContributions +
        inputs.healthInsurancePremiums +
        fsa +
        core.studentLoanDeduction +
        totalEducatorExpenses(inputs);

    const totalContributions =
        inputs.retirementContributions +
        spouseRetirementContributions +
        inputs.iraContributions +
        spouseIraContributions +
        inputs.hsaContributions +
        inputs.healthInsurancePremiums +
        fsa;

    const limits = contributionLimits(inputs);
    const retirementLimit = limits.retirement;
    const iraLimit = limits.ira;
    const spouseIraLimit = limits.spouseIra;

    const payroll = calculatePayrollTax(inputs);
    const stateTax = calculateStateTax(inputs, core.agi, payroll.payrollWages, core.taxableSocialSecurity);
    const stateIncomeTax = stateTax?.incomeTax ?? 0;
    const statePayrollTax = stateTax?.disabilityInsurance ?? 0;
    const totalIncome = inputs.grossIncome + inputs.pensionIncome + inputs.socialSecurityBenefits;

    // A 401(k) comes out of your own pay
    const yourWages = inputs.grossIncome - (isJoint ? inputs.spouseWages : 0);
    const maxAdditional401k = yourWages > 0 ? Math.max(0, retirementLimit - inputs.retirementContributions) : 0;
    const maxAdditionalIRA = Math.max(0, iraLimit - inputs.iraContributions);
    const maxAdditionalSpouseIRA = isJoint ? Math.max(0, spouseIraLimit - spouseIraContributions) : 0;

    return {
        ...core,
        grossIncome: inputs.grossIncome,
        pensionIncome: inputs.pensionIncome,
        socialSecurityBenefits: inputs.socialSecurityBenefits,
        totalIncome,
        retirementContributions: inputs.retirementContributions,
        spouseRetirementContributions,
        iraContributions: inputs.iraContributions,
        spouseIraContributions,
        hsaContributions: inputs.hsaContributions,
        healthInsurancePremiums: inputs.healthInsurancePremiums,
        fsaContributions: inputs.fsaContributions,
        studentLoanInterest: inputs.studentLoanInterest,
        educatorExpenses: inputs.educatorExpenses,
        totalDeductions,
        rothCatchUpContributions: retirement.roth,
        totalContributions,
        effectiveRate: totalIncome > 0 ? (core.netIncomeTax / totalIncome) * 100 : 0,
        ...payroll,
        stateTax,
        stateIncomeTax,
        statePayrollTax,
        takeHomePay: totalIncome - core.netIncomeTax - payroll.payrollTax - totalContributions -
            stateIncomeTax - statePayrollTax,
        bracketInfo: getBracketInfo(bracket),
        year,
        potentialSavings401k: maxAdditional401k > 0
            ? estimateTaxSavings(inputs, Math.min(1000, maxAdditional401k), 0)
            : null,
        potentialSavingsIRA: maxAdditionalIRA > 0
            ? estimateTaxSavings(inputs, 0, Math.min(1000, maxAdditionalIRA))
            : null,
        potentialSavingsMax401k: maxAdditional401k > 0
            ? estimateTaxSavings(inputs, maxAdditional401k, 0)
            : null,
        potentialSavingsMaxIRA: maxAdditionalIRA > 0
            ? estimateTaxSavings(inputs, 0, maxAdditionalIRA)
            : null,
        maxAdditional401k,
        maxAdditionalIRA,
        maxAdditionalSpouseIRA,
        retirementLimit,
        iraLimit
    };
}
