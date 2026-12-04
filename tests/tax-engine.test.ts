// Runs fixtures/tax-cases.json against the TypeScript engine.
// The Swift TaxEngine tests (ios/TaxEngine) read the same file.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { calculateTax, type TaxInputs } from '../lib/tax-calculations';
import { calculateTaxBracketBreakdown } from '../lib/utils';
import { checkRothIRAEligibility, calculateIRAContributionRecommendations, calculateTraditionalIRADeductible, iraCoaching } from '../lib/ira-calculations';
import { TAX_YEAR_DATA, type FilingStatus, type TaxYear } from '../lib/data';
import { CALIFORNIA_DATA, calculateStateTax, californiaScheduleTax, californiaBracketBreakdown } from '../lib/state-tax';
import { contributionLimits, normalizeInputs } from '../lib/limits';

interface FixtureCase {
    name: string;
    inputs: Partial<TaxInputs>;
    expected: Record<string, number>;
}

/** Cleaned-up inputs or limits: fields can be numbers, switches or an age group */
interface FieldCase {
    name: string;
    inputs: Partial<TaxInputs>;
    expected: Record<string, number | boolean | string>;
}

const defaults: TaxInputs = {
    year: 2026,
    filingStatus: 'single',
    grossIncome: 0,
    spouseWages: 0,
    pensionIncome: 0,
    socialSecurityBenefits: 0,
    ageGroup: 'under50',
    spouseAgeGroup: 'under50',
    numChildren: 0,
    numOtherDependents: 0,
    retirementContributions: 0,
    spouseRetirementContributions: 0,
    isHighEarnerLastYear: false,
    isSpouseHighEarnerLastYear: false,
    iraContributions: 0,
    spouseIraContributions: 0,
    isNonDeductibleIRA: false,
    isSpouseNonDeductibleIRA: false,
    hsaCoverageType: 'none',
    hsaContributions: 0,
    healthInsurancePremiums: 0,
    fsaContributions: 0,
    spouseFsaContributions: 0,
    studentLoanInterest: 0,
    educatorExpenses: 0,
    spouseEducatorExpenses: 0,
    isCoveredByEmployerPlan: false,
    isSpouseCoveredByEmployerPlan: false,
    qualifiedTips: 0,
    qualifiedOvertime: 0,
    carLoanInterest: 0,
    charitableDonations: 0,
    state: 'none',
    isRenter: false
};

// Compiled output runs from .test-build/tests, so resolve from the repo root
const fixturePath = join(process.cwd(), 'fixtures', 'tax-cases.json');
interface RothCase {
    name: string;
    magi: number;
    filingStatus: FilingStatus;
    year: TaxYear;
    isEligibleForCatchUp: boolean;
    expectedAllowed: number;
    expectedEligible: boolean;
}

const { cases, limitCases, normalizeCases, rothCases, caTaxTable2025, caScheduleCases } = JSON.parse(readFileSync(fixturePath, 'utf8')) as {
    cases: FixtureCase[];
    limitCases: FieldCase[];
    normalizeCases: FieldCase[];
    rothCases: RothCase[];
    caTaxTable2025: { rows: [number, number, number, number, number][] };
    caScheduleCases: { cases: { year: TaxYear; filingStatus: FilingStatus; taxableIncome: number; expectedTax: number }[] };
};

test('California 2025 tax matches FTB tax table rows', () => {
    const ca = CALIFORNIA_DATA[2025];
    const columns: [FilingStatus, number][] = [['single', 2], ['marriedSeparately', 2], ['marriedJointly', 3], ['headOfHousehold', 4]];
    for (const row of caTaxTable2025.rows) {
        const [from, to] = row;
        for (const [status, col] of columns) {
            const std = status === 'marriedJointly' || status === 'headOfHousehold' ? ca.standardDeduction.joint : ca.standardDeduction.single;
            for (const taxable of [from, Math.floor((from + to) / 2), to]) {
                const r = calculateStateTax({
                    state: 'CA', year: 2025, filingStatus: status, ageGroup: 'under50', spouseAgeGroup: 'under50',
                    numChildren: 0, numOtherDependents: 0, hsaContributions: 0, educatorExpenses: 0,
                    spouseEducatorExpenses: 0, isRenter: false
                }, taxable + std, 0)!;
                assert.equal(r.taxBeforeCredits, row[col], `${status} taxable ${taxable}`);
            }
        }
    }
});

test('California rate schedules match FTB published amounts', () => {
    for (const c of caScheduleCases.cases) {
        const tax = californiaScheduleTax(c.year, c.filingStatus, c.taxableIncome);
        assert.ok(Math.abs(tax - c.expectedTax) < 0.005, `${c.year} ${c.filingStatus} ${c.taxableIncome}: expected ${c.expectedTax}, got ${tax}`);
    }
});

for (const c of cases) {
    test(c.name, () => {
        const inputs = { ...defaults, ...c.inputs };
        const result = calculateTax(inputs);

        for (const [key, expected] of Object.entries(c.expected)) {
            // "stateTax.incomeTax" reads a nested field
            const actual = key.split('.').reduce<unknown>((v, k) => (v as Record<string, unknown> | null)?.[k], result) as number;
            assert.ok(
                Math.abs(actual - expected) < 0.005,
                `${key}: expected ${expected}, got ${actual}`
            );
        }

        const breakdown = calculateTaxBracketBreakdown(result.taxableIncome, inputs.filingStatus, inputs.year);
        const sum = breakdown.reduce((s, b) => s + b.taxInBracket, 0);
        assert.ok(
            Math.abs(sum - result.taxBeforeCredits) < 0.01,
            `bracket breakdown sums to ${sum}, taxBeforeCredits is ${result.taxBeforeCredits}`
        );
    });
}

for (const c of limitCases) {
    test(`Limits: ${c.name}`, () => {
        const limits = contributionLimits({ ...defaults, ...c.inputs }) as unknown as Record<string, unknown>;
        for (const [key, expected] of Object.entries(c.expected)) {
            assert.equal(limits[key], expected, key);
        }
    });
}

for (const c of normalizeCases) {
    test(`Clean-up: ${c.name}`, () => {
        const original = { ...defaults, ...c.inputs };
        const cleaned = normalizeInputs(original) as unknown as Record<string, unknown>;
        for (const [key, expected] of Object.entries(c.expected)) {
            assert.equal(cleaned[key], expected, key);
        }
        // Pure: what was typed stays as it was (the web form restores it when a switch goes back)
        assert.deepEqual(original, { ...defaults, ...c.inputs });
        // Cleaning twice changes nothing
        assert.deepEqual(normalizeInputs(cleaned as unknown as TaxInputs), cleaned);
    });
}

for (const c of rothCases) {
    test(`Roth: ${c.name}`, () => {
        const r = checkRothIRAEligibility(c.magi, c.filingStatus, c.year, c.isEligibleForCatchUp);
        const allowed = r.isEligible ? (r.allowedContribution ?? r.maxContribution) : 0;
        assert.equal(r.isEligible, c.expectedEligible);
        assert.ok(Math.abs(allowed - c.expectedAllowed) < 0.005, `allowed: expected ${c.expectedAllowed}, got ${allowed}`);
    });
}

// Each bracket's base must equal the tax on all lower brackets, and each
// formula must agree with base + rate × (income above the previous bracket).
test('bracket tables are internally consistent', () => {
    for (const [year, data] of Object.entries(TAX_YEAR_DATA)) {
        for (const [status, brackets] of Object.entries(data.brackets)) {
            let previousMax = 0;
            let taxBelow = 0;
            brackets.forEach((b, i) => {
                const where = `${year} ${status} bracket ${i}`;
                assert.ok(Math.abs(b.base - taxBelow) < 0.001, `${where}: base ${b.base}, expected ${taxBelow}`);
                if (i > 0) assert.equal(b.min, previousMax + 1, `${where}: min`);
                const x = b.max === Infinity ? previousMax + 1000 : (previousMax + b.max) / 2;
                assert.ok(Math.abs(b.formula(x) - (taxBelow + (x - previousMax) * b.rate)) < 0.001, `${where}: formula`);
                if (b.max !== Infinity) taxBelow += (b.max - previousMax) * b.rate;
                previousMax = b.max;
            });
        }
    }
});

test('California bracket rows add up to the rate-schedule tax', () => {
    const statuses: FilingStatus[] = ['single', 'marriedJointly', 'headOfHousehold', 'marriedSeparately'];
    for (const year of [2025, 2026, 2027] as TaxYear[]) {
        for (const status of statuses) {
            for (const taxable of [0, 30, 11079, 50000, 99999, 150000, 400000, 800000, 2000000]) {
                const rows = californiaBracketBreakdown(year, status, taxable);
                const total = rows.reduce((sum, r) => sum + r.taxInBracket, 0);
                assert.ok(Math.abs(total - californiaScheduleTax(year, status, taxable)) < 0.05, `${year} ${status} ${taxable}`);
                assert.equal(rows.filter(r => r.isActive).length, 1);
                assert.equal(rows.reduce((sum, r) => sum + r.incomeInBracket, 0), taxable);
            }
        }
    }
});

// ---- IRA eligibility, checked against an independent copy of the IRS rules ----
// Dollar figures typed straight from IRS releases (IR-2024-285, IR-2025-111, IR-2026-136)
// and Pub 590-A (2025), not read from lib/data.ts, so a typo there fails here.
const IRS_IRA: Record<number, {
    limit: number; catchUp: number;
    tradSingleCovered: [number, number]; tradJointCovered: [number, number]; tradSpouseCovered: [number, number];
    rothSingle: [number, number]; rothJoint: [number, number];
}> = {
    2025: { limit: 7000, catchUp: 1000, tradSingleCovered: [79000, 89000], tradJointCovered: [126000, 146000], tradSpouseCovered: [236000, 246000], rothSingle: [150000, 165000], rothJoint: [236000, 246000] },
    2026: { limit: 7500, catchUp: 1100, tradSingleCovered: [81000, 91000], tradJointCovered: [129000, 149000], tradSpouseCovered: [242000, 252000], rothSingle: [153000, 168000], rothJoint: [242000, 252000] },
    2027: { limit: 7500, catchUp: 1100, tradSingleCovered: [83000, 93000], tradJointCovered: [133000, 153000], tradSpouseCovered: [250000, 260000], rothSingle: [158000, 173000], rothJoint: [250000, 260000] },
};

/** Pub 590-A worksheet rounding: up to the next $10; more than $0 but under $200 becomes $200 */
const irsRound = (x: number) => { const r = Math.ceil(Math.round(x * 100) / 100 / 10) * 10; return r > 0 && r < 200 ? 200 : r; };

/**
 * Worksheet 1-2 with Tables 1-2 / 1-3 (spouses assumed to live together).
 * Line 4 is figured on the dollar limit; lines 5–7 then cap it at compensation.
 */
function worksheet1_2(year: number, status: FilingStatus, you: boolean, spouse: boolean, magi: number, limit: number, compensation: number): number {
    const t = IRS_IRA[year];
    let range: [number, number] | null = null;
    if (status === 'single' || status === 'headOfHousehold') range = you ? t.tradSingleCovered : null;
    else if (status === 'marriedJointly') range = you ? t.tradJointCovered : spouse ? t.tradSpouseCovered : null;
    else range = you || spouse ? [0, 10000] : null;
    const line5 = compensation;
    if (!range) return Math.min(limit, line5);                  // Table 1-3: full deduction at any income
    if (magi >= range[1]) return 0;                              // line 2 ≥ line 1: stop
    const line3 = range[1] - magi;
    if (line3 >= range[1] - range[0]) return Math.min(limit, line5); // full deduction
    const line4 = irsRound(line3 * limit / (range[1] - range[0]));   // 35%/70% of line 3 in 2025
    return Math.min(line4, line5, limit);
}

/** Worksheet 2-2 lines 1–8 (Roth room before any Traditional contribution) */
function worksheet2_2(year: number, status: FilingStatus, magi: number, limit: number, compensation: number): number {
    const t = IRS_IRA[year];
    const [start, end] = status === 'marriedJointly' ? t.rothJoint : status === 'marriedSeparately' ? [0, 10000] : t.rothSingle;
    const line6 = Math.min(limit, compensation);
    if (magi >= end) return 0;                                   // Table 2-1: can't contribute
    const line3 = magi - start;
    if (line3 <= 0) return line6;                                // Table 2-1: full limit
    const line5 = Math.min(1, line3 / (end - start));
    return Math.min(line6, irsRound(line6 - line5 * line6));     // line 8
}

test('IRA recommendations follow Worksheets 1-2 and 2-2 for every status, coverage, income and pay level', () => {
    const statuses: FilingStatus[] = ['single', 'headOfHousehold', 'marriedJointly', 'marriedSeparately'];
    let checked = 0;
    for (const year of [2025, 2026, 2027] as TaxYear[]) {
        for (const status of statuses) {
            for (const you of [false, true]) {
                for (const spouse of [false, true]) {
                    for (const catchUp of [false, true]) {
                        const limit = IRS_IRA[year].limit + (catchUp ? IRS_IRA[year].catchUp : 0);
                        for (const comp of [Infinity, 0, 150, 3800, 7200, 100000]) {
                            for (let magi = 0; magi <= 300000; magi += 250) {
                                const where = `${year} ${status} you=${you} spouse=${spouse} catchUp=${catchUp} comp=${comp} magi=${magi}`;
                                const rec = calculateIRAContributionRecommendations(magi, status, you, spouse, year, catchUp, 0, comp);
                                const base = Math.min(limit, comp);
                                const trad = worksheet1_2(year, status, you, spouse, magi, limit, comp);
                                const rothRoom = worksheet2_2(year, status, magi, limit, comp);
                                const roth = Math.min(rothRoom, base - trad);   // Worksheet 2-2 lines 9–11
                                assert.equal(rec.globalLimit, base, where);
                                assert.equal(rec.recommendedTrad, trad, `Traditional: ${where}`);
                                assert.equal(rec.rothAllowed, rothRoom, `Roth room: ${where}`);
                                assert.equal(rec.recommendedRoth, roth, `Roth: ${where}`);
                                assert.equal(rec.recommendedTrad + rec.recommendedRoth + rec.nonDeductibleRoom, base, where);

                                const steps = iraCoaching(rec, year, 0, 'you', new Date(2026, 0, 1)).join(' ');
                                if (trad === 0) assert.ok(!/(Put|put) [^.]*in a Traditional IRA(?! as a non-deductible)/.test(steps) || /non-deductible/.test(steps), `Traditional with no deduction: ${where}`);
                                if (trad === 0) assert.ok(!/deductible\.|the part you can deduct/.test(steps), `claims a deduction: ${where}`);
                                if (rothRoom === 0) assert.ok(!/in a Roth IRA|Roth IRA can take|Roth IRA is also open/.test(steps), `direct Roth past the limit: ${where}`);
                                if (base === 0) assert.match(steps, /earned income/);
                                checked++;
                            }
                        }
                    }
                }
            }
        }
    }
    assert.ok(checked > 690000, `${checked} cases`);
});

// Worked examples printed in Pub 590-A (2025)
// The Pub prints $6,825 here, but its own line 4 rule ("round it to the next highest multiple
// of $10") and IRC §219(g)(2)(C) (the $175 reduction "rounded to the next lowest $10" = $170)
// both give $7,000 − $170 = $6,830. The statute wins over the misprinted example.
test('Pub 590-A Example 1 (per IRC §219(g)(2)): MFJ, you covered, MAGI $126,500 → $6,830; spouse not covered → $7,000', () => {
    assert.equal(calculateTraditionalIRADeductible(126500, 'marriedJointly', true, false, 7000, 2025).deductibleAmount, 6830);
    assert.equal(calculateTraditionalIRADeductible(126500, 'marriedJointly', false, true, 7000, 2025).deductibleAmount, 7000);
});

test('Pub 590-A Example 2: MFJ, MAGI $238,500 → covered spouse $0, non-covered spouse $5,250', () => {
    assert.equal(calculateTraditionalIRADeductible(238500, 'marriedJointly', true, false, 7000, 2025).deductibleAmount, 0);
    const spouse = calculateTraditionalIRADeductible(238500, 'marriedJointly', false, true, 7000, 2025);
    assert.equal(spouse.deductibleAmount, 5250);
    // Spouse with no pay: the couple's $45,500 less your $7,000 = $38,500 of room (line 5)
    const rec = calculateIRAContributionRecommendations(238500, 'marriedJointly', false, true, 2025, false, 0, 45500 - 7000);
    assert.equal(rec.recommendedTrad, 5250);
});

test('Pub 590-A: single, covered, MAGI $90,000 → not deductible', () => {
    const rec = calculateIRAContributionRecommendations(90000, 'single', true, false, 2025, false);
    assert.equal(rec.recommendedTrad, 0);
    assert.equal(rec.recommendedRoth, 7000);
    assert.match(iraCoaching(rec, 2025, 0, 'you', new Date(2026, 0, 1))[0], /^Skip the Traditional IRA/);
});

test('Pub 590-A Worksheet 2-2 example: single, MAGI $151,000 → Roth limit $6,540', () => {
    assert.equal(checkRothIRAEligibility(151000, 'single', 2025).allowedContribution, 6540);
    // Table 2-1: "less than $150,000" is full, and $150,000 itself reduces by $0
    assert.equal(calculateIRAContributionRecommendations(150000, 'single', false, false, 2025, false).rothAllowed, 7000);
});

test('Pub 590-A: earned income caps the limit (Danny $3,500, Gina $24,000, spousal $3,800 + $48,000)', () => {
    assert.equal(calculateIRAContributionRecommendations(3500, 'single', false, false, 2025, false, 0, 3500).globalLimit, 3500);
    assert.equal(calculateIRAContributionRecommendations(24000, 'single', false, false, 2025, false, 0, 24000).globalLimit, 7000);
    // Both 53, joint: each can put in $8,000 out of $51,800 of combined pay
    const you = calculateIRAContributionRecommendations(51800, 'marriedJointly', false, false, 2025, true, 0, 51800);
    const spouse = calculateIRAContributionRecommendations(51800, 'marriedJointly', false, false, 2025, true, 0, 51800 - you.globalLimit);
    assert.equal(you.globalLimit, 8000);
    assert.equal(spouse.globalLimit, 8000);
    // Separate returns: $3,800 is all the lower earner can put in
    assert.equal(calculateIRAContributionRecommendations(3800, 'marriedSeparately', false, false, 2025, true, 0, 3800).globalLimit, 3800);
});

test('Roth Worksheet 2-2 line 6: the reduction starts from pay when pay is under the limit', () => {
    // Pay $4,000, MAGI halfway through the 2026 single range: $4,000 − $2,000 = $2,000, not min($4,000, $3,750)
    const r = checkRothIRAEligibility(160500, 'single', 2026, false, 4000);
    assert.equal(r.allowedContribution, 2000);
});

test('IRA: married filing separately, spouse covered, gets the $0–$10,000 range', () => {
    const info = calculateTraditionalIRADeductible(60000, 'marriedSeparately', false, true, 7500, 2026);
    assert.equal(info.deductibleAmount, 0);
    assert.ok(info.isNonDeductible);
    const rec = calculateIRAContributionRecommendations(60000, 'marriedSeparately', false, true, 2026, false);
    assert.equal(rec.recommendedTrad, 0);
    assert.equal(rec.recommendedRoth, 0);
    assert.match(iraCoaching(rec, 2026, 0)[0], /backdoor Roth/);
});

test('IRA coaching: split at a partial Traditional deduction', () => {
    // Single, covered, 2026: $86,000 is halfway through $81k–$91k → $3,750 deductible, $3,750 to Roth
    const rec = calculateIRAContributionRecommendations(86000, 'single', true, false, 2026, false);
    assert.equal(rec.recommendedTrad, 3750);
    assert.equal(rec.recommendedRoth, 3750);
    const steps = iraCoaching(rec, 2026, 900, 'you', new Date(2026, 11, 2));
    assert.match(steps[0], /^Split it: put \$3,750 in a Traditional IRA .* and \$3,750 in a Roth IRA/);
    assert.equal(steps.at(-1), "You have until April 15, 2027 to contribute for 2026 (extensions don't add time).");
});

test('IRA coaching: full deduction mentions the Roth option only when Roth is open', () => {
    const low = calculateIRAContributionRecommendations(60000, 'single', false, false, 2026, false);
    assert.match(iraCoaching(low, 2026, 0).join(' '), /Roth IRA is also open/);
    const high = calculateIRAContributionRecommendations(200000, 'single', false, false, 2026, false);
    assert.equal(high.recommendedTrad, 7500);
    assert.doesNotMatch(iraCoaching(high, 2026, 0).join(' '), /Roth IRA is also open/);
});

test('IRA coaching: deadline is April 15 of the next year and is flagged once passed', () => {
    const rec = calculateIRAContributionRecommendations(60000, 'single', false, false, 2025, false);
    assert.match(iraCoaching(rec, 2025, 0, 'you', new Date(2026, 3, 15, 23)).at(-1)!, /until April 15, 2026/);
    assert.match(iraCoaching(rec, 2025, 0, 'you', new Date(2026, 3, 16)).at(-1)!, /was April 15, 2026/);
});

test('IRA: the deduction on the return is capped at earned income', () => {
    const none = calculateIRAContributionRecommendations(0, 'single', false, false, 2026, false, 0, 0);
    assert.equal(none.recommendedTrad + none.recommendedRoth, 0);
    assert.match(iraCoaching(none, 2026, 0)[0], /earned income/);
    assert.equal(calculateTax({ ...defaults, grossIncome: 3000, iraContributions: 7500 }).iraDeduction, 3000);
    // Joint: the second IRA only gets what the first leaves
    const joint = calculateTax({ ...defaults, filingStatus: 'marriedJointly', grossIncome: 10000, iraContributions: 7500, spouseIraContributions: 7500 });
    assert.equal(joint.iraDeduction, 10000);
});
