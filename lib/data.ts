// Tax Year Data - Organized by year for easy maintenance and updates

export interface IRALimitSet {
    full?: number;
    phaseOutStart: number;
    phaseOutEnd: number;
}

export const TAX_YEAR_DATA = {
    2025: {
        brackets: {
            single: [
                { rate: 0.10, min: 0, max: 11925, base: 0, formula: (amount: number) => amount * 0.10 },
                { rate: 0.12, min: 11926, max: 48475, base: 1192.50, formula: (amount: number) => ((amount - 11925) * 0.12) + 1192.50 },
                { rate: 0.22, min: 48476, max: 103350, base: 5578.50, formula: (amount: number) => ((amount - 48475) * 0.22) + 5578.50 },
                { rate: 0.24, min: 103351, max: 197300, base: 17651, formula: (amount: number) => ((amount - 103350) * 0.24) + 17651 },
                { rate: 0.32, min: 197301, max: 250525, base: 40199, formula: (amount: number) => ((amount - 197300) * 0.32) + 40199 },
                { rate: 0.35, min: 250526, max: 626350, base: 57231, formula: (amount: number) => ((amount - 250525) * 0.35) + 57231 },
                { rate: 0.37, min: 626351, max: Infinity, base: 188769.75, formula: (amount: number) => ((amount - 626350) * 0.37) + 188769.75 }
            ],
            headOfHousehold: [
                { rate: 0.10, min: 0, max: 17000, base: 0, formula: (amount: number) => amount * 0.10 },
                { rate: 0.12, min: 17001, max: 64850, base: 1700, formula: (amount: number) => ((amount - 17000) * 0.12) + 1700 },
                { rate: 0.22, min: 64851, max: 103350, base: 7442, formula: (amount: number) => ((amount - 64850) * 0.22) + 7442 },
                { rate: 0.24, min: 103351, max: 197300, base: 15912, formula: (amount: number) => ((amount - 103350) * 0.24) + 15912 },
                { rate: 0.32, min: 197301, max: 250500, base: 38460, formula: (amount: number) => ((amount - 197300) * 0.32) + 38460 },
                { rate: 0.35, min: 250501, max: 626350, base: 55484, formula: (amount: number) => ((amount - 250500) * 0.35) + 55484 },
                { rate: 0.37, min: 626351, max: Infinity, base: 187031.50, formula: (amount: number) => ((amount - 626350) * 0.37) + 187031.50 }
            ],
            marriedJointly: [
                { rate: 0.10, min: 0, max: 23850, base: 0, formula: (amount: number) => amount * 0.10 },
                { rate: 0.12, min: 23851, max: 96950, base: 2385, formula: (amount: number) => ((amount - 23850) * 0.12) + 2385 },
                { rate: 0.22, min: 96951, max: 206700, base: 11157, formula: (amount: number) => ((amount - 96950) * 0.22) + 11157 },
                { rate: 0.24, min: 206701, max: 394600, base: 35302, formula: (amount: number) => ((amount - 206700) * 0.24) + 35302 },
                { rate: 0.32, min: 394601, max: 501050, base: 80398, formula: (amount: number) => ((amount - 394600) * 0.32) + 80398 },
                { rate: 0.35, min: 501051, max: 751600, base: 114462, formula: (amount: number) => ((amount - 501050) * 0.35) + 114462 },
                { rate: 0.37, min: 751601, max: Infinity, base: 202154.50, formula: (amount: number) => ((amount - 751600) * 0.37) + 202154.50 }
            ],
            marriedSeparately: [
                { rate: 0.10, min: 0, max: 11925, base: 0, formula: (amount: number) => amount * 0.10 },
                { rate: 0.12, min: 11926, max: 48475, base: 1192.50, formula: (amount: number) => ((amount - 11925) * 0.12) + 1192.50 },
                { rate: 0.22, min: 48476, max: 103350, base: 5578.50, formula: (amount: number) => ((amount - 48475) * 0.22) + 5578.50 },
                { rate: 0.24, min: 103351, max: 197300, base: 17651, formula: (amount: number) => ((amount - 103350) * 0.24) + 17651 },
                { rate: 0.32, min: 197301, max: 250525, base: 40199, formula: (amount: number) => ((amount - 197300) * 0.32) + 40199 },
                { rate: 0.35, min: 250526, max: 375800, base: 57231, formula: (amount: number) => ((amount - 250525) * 0.35) + 57231 },
                { rate: 0.37, min: 375801, max: Infinity, base: 101077.25, formula: (amount: number) => ((amount - 375800) * 0.37) + 101077.25 }
            ]
        },
        standardDeductions: {
            single: 15750,
            headOfHousehold: 23625,
            marriedJointly: 31500,
            marriedSeparately: 15750
        },
        age65PlusDeductions: {
            single: 2000,
            headOfHousehold: 2000,
            marriedJointly: 1600,
            marriedSeparately: 1600
        },
        childTaxCredit: 2200,
        otherDependentCredit: 500,
        // Credits phase out by $50 per $1,000 (or fraction) of MAGI above the threshold
        childCreditPhaseOut: { joint: 400000, other: 200000 },
        // Refundable part of the Child Tax Credit (Schedule 8812): up to this much per child,
        // limited to 15% of earned income above $2,500
        refundableChildCredit: { maxPerChild: 1700, earnedIncomeThreshold: 2500, rate: 0.15 },
        // Employee payroll taxes (FICA). Social Security stops at the wage base, per worker.
        payroll: {
            socialSecurityRate: 0.062,
            socialSecurityWageBase: 176100,
            medicareRate: 0.0145,
            additionalMedicareRate: 0.009,
            additionalMedicareThreshold: { single: 200000, headOfHousehold: 200000, marriedJointly: 250000, marriedSeparately: 125000 }
        },
        // OBBBA senior deduction (2025-2028): $6,000 per person 65+, reduced by 6% of MAGI over threshold
        seniorDeduction: { amount: 6000, phaseOutRate: 0.06, joint: 150000, other: 75000 },
        // OBBBA deductions taken after AGI (Schedule 1-A, 2025-2028), phased out on MAGI over the threshold.
        // Tips and overtime: $100 per full $1,000 over; married filing separately can't claim them.
        // Car loan interest (new US-assembled vehicle, loan after 2024): $200 per $1,000 or part over.
        tipsDeduction: { max: 25000, joint: 300000, other: 150000, reductionPer1000: 100 },
        overtimeDeduction: { maxJoint: 25000, maxOther: 12500, joint: 300000, other: 150000, reductionPer1000: 100 },
        carLoanInterestDeduction: { max: 10000, joint: 200000, other: 100000, reductionPer1000: 200 },
        // Cash gifts to charity for people taking the standard deduction (starts 2026)
        charitableDeduction: { joint: 0, other: 0 },
        retirementLimit: {
            standard: 23500,
            catchUp: 7500,
            max: 31000,
            // SECURE 2.0: larger catch-up for anyone 60 to 63 at year end
            superCatchUp: 11250,
            // Catch-ups must be Roth when last year's pay from the employer was over this.
            // IRS transition relief covered 2025, so the rule starts in 2026.
            rothCatchUpWageThreshold: null as number | null
        },
        iraLimit: {
            standard: 7000,
            catchUp: 1000,
            max: 8000
        },
        hsaLimit: {
            selfOnly: 4300,
            family: 8550,
            catchUp: 1000
        },
        fsaLimit: 3300,
        studentLoanInterestLimit: 2500,
        studentLoanPhaseOut: {
            joint: { phaseOutStart: 170000, phaseOutEnd: 200000 },
            other: { phaseOutStart: 85000, phaseOutEnd: 100000 }
        },
        educatorExpensesLimit: 300,
        traditionalIraDeductionLimits: {
            singleCovered: { full: 79000, phaseOutStart: 79000, phaseOutEnd: 89000 } as IRALimitSet,
            headOfHouseholdCovered: { full: 79000, phaseOutStart: 79000, phaseOutEnd: 89000 } as IRALimitSet,
            marriedBothCovered: { full: 126000, phaseOutStart: 126000, phaseOutEnd: 146000 } as IRALimitSet,
            marriedOneCovered: { full: 236000, phaseOutStart: 236000, phaseOutEnd: 246000 } as IRALimitSet,
            marriedSeparateCovered: { phaseOutStart: 0, phaseOutEnd: 10000 } as IRALimitSet
        },
        rothIraLimits: {
            single: { phaseOutStart: 150000, phaseOutEnd: 165000 },
            headOfHousehold: { phaseOutStart: 150000, phaseOutEnd: 165000 },
            marriedJointly: { phaseOutStart: 236000, phaseOutEnd: 246000 },
            marriedSeparately: { phaseOutStart: 0, phaseOutEnd: 10000 }
        }
    },
    2026: {
        brackets: {
            single: [
                { rate: 0.10, min: 0, max: 12400, base: 0, formula: (amount: number) => amount * 0.10 },
                { rate: 0.12, min: 12401, max: 50400, base: 1240, formula: (amount: number) => ((amount - 12400) * 0.12) + 1240 },
                { rate: 0.22, min: 50401, max: 105700, base: 5800, formula: (amount: number) => ((amount - 50400) * 0.22) + 5800 },
                { rate: 0.24, min: 105701, max: 201775, base: 17966, formula: (amount: number) => ((amount - 105700) * 0.24) + 17966 },
                { rate: 0.32, min: 201776, max: 256225, base: 41024, formula: (amount: number) => ((amount - 201775) * 0.32) + 41024 },
                { rate: 0.35, min: 256226, max: 640600, base: 58448, formula: (amount: number) => ((amount - 256225) * 0.35) + 58448 },
                { rate: 0.37, min: 640601, max: Infinity, base: 192979.25, formula: (amount: number) => ((amount - 640600) * 0.37) + 192979.25 }
            ],
            headOfHousehold: [
                { rate: 0.10, min: 0, max: 17700, base: 0, formula: (amount: number) => amount * 0.10 },
                { rate: 0.12, min: 17701, max: 67450, base: 1770, formula: (amount: number) => ((amount - 17700) * 0.12) + 1770 },
                { rate: 0.22, min: 67451, max: 105700, base: 7740, formula: (amount: number) => ((amount - 67450) * 0.22) + 7740 },
                { rate: 0.24, min: 105701, max: 201750, base: 16155, formula: (amount: number) => ((amount - 105700) * 0.24) + 16155 },
                { rate: 0.32, min: 201751, max: 256200, base: 39207, formula: (amount: number) => ((amount - 201750) * 0.32) + 39207 },
                { rate: 0.35, min: 256201, max: 640600, base: 56631, formula: (amount: number) => ((amount - 256200) * 0.35) + 56631 },
                { rate: 0.37, min: 640601, max: Infinity, base: 191171, formula: (amount: number) => ((amount - 640600) * 0.37) + 191171 }
            ],
            marriedJointly: [
                { rate: 0.10, min: 0, max: 24800, base: 0, formula: (amount: number) => amount * 0.10 },
                { rate: 0.12, min: 24801, max: 100800, base: 2480, formula: (amount: number) => ((amount - 24800) * 0.12) + 2480 },
                { rate: 0.22, min: 100801, max: 211400, base: 11600, formula: (amount: number) => ((amount - 100800) * 0.22) + 11600 },
                { rate: 0.24, min: 211401, max: 403550, base: 35932, formula: (amount: number) => ((amount - 211400) * 0.24) + 35932 },
                { rate: 0.32, min: 403551, max: 512450, base: 82048, formula: (amount: number) => ((amount - 403550) * 0.32) + 82048 },
                { rate: 0.35, min: 512451, max: 768700, base: 116896, formula: (amount: number) => ((amount - 512450) * 0.35) + 116896 },
                { rate: 0.37, min: 768701, max: Infinity, base: 206583.50, formula: (amount: number) => ((amount - 768700) * 0.37) + 206583.50 }
            ],
            marriedSeparately: [
                { rate: 0.10, min: 0, max: 12400, base: 0, formula: (amount: number) => amount * 0.10 },
                { rate: 0.12, min: 12401, max: 50400, base: 1240, formula: (amount: number) => ((amount - 12400) * 0.12) + 1240 },
                { rate: 0.22, min: 50401, max: 105700, base: 5800, formula: (amount: number) => ((amount - 50400) * 0.22) + 5800 },
                { rate: 0.24, min: 105701, max: 201775, base: 17966, formula: (amount: number) => ((amount - 105700) * 0.24) + 17966 },
                { rate: 0.32, min: 201776, max: 256225, base: 41024, formula: (amount: number) => ((amount - 201775) * 0.32) + 41024 },
                { rate: 0.35, min: 256226, max: 384350, base: 58448, formula: (amount: number) => ((amount - 256225) * 0.35) + 58448 },
                { rate: 0.37, min: 384351, max: Infinity, base: 103291.75, formula: (amount: number) => ((amount - 384350) * 0.37) + 103291.75 }
            ]
        },
        standardDeductions: {
            single: 16100,
            headOfHousehold: 24150,
            marriedJointly: 32200,
            marriedSeparately: 16100
        },
        age65PlusDeductions: {
            single: 2050,
            headOfHousehold: 2050,
            marriedJointly: 1650,
            marriedSeparately: 1650
        },
        childTaxCredit: 2200,
        otherDependentCredit: 500,
        childCreditPhaseOut: { joint: 400000, other: 200000 },
        // Refundable part of the Child Tax Credit (Schedule 8812): up to this much per child,
        // limited to 15% of earned income above $2,500
        refundableChildCredit: { maxPerChild: 1700, earnedIncomeThreshold: 2500, rate: 0.15 },
        // Employee payroll taxes (FICA). Social Security stops at the wage base, per worker.
        payroll: {
            socialSecurityRate: 0.062,
            socialSecurityWageBase: 184500,
            medicareRate: 0.0145,
            additionalMedicareRate: 0.009,
            additionalMedicareThreshold: { single: 200000, headOfHousehold: 200000, marriedJointly: 250000, marriedSeparately: 125000 }
        },
        seniorDeduction: { amount: 6000, phaseOutRate: 0.06, joint: 150000, other: 75000 },
        // OBBBA deductions taken after AGI (Schedule 1-A, 2025-2028), phased out on MAGI over the threshold.
        // Tips and overtime: $100 per full $1,000 over; married filing separately can't claim them.
        // Car loan interest (new US-assembled vehicle, loan after 2024): $200 per $1,000 or part over.
        tipsDeduction: { max: 25000, joint: 300000, other: 150000, reductionPer1000: 100 },
        overtimeDeduction: { maxJoint: 25000, maxOther: 12500, joint: 300000, other: 150000, reductionPer1000: 100 },
        carLoanInterestDeduction: { max: 10000, joint: 200000, other: 100000, reductionPer1000: 200 },
        // Cash gifts to charity for people taking the standard deduction (starts 2026)
        charitableDeduction: { joint: 2000, other: 1000 },
        // Notice 2025-67: the 60-63 catch-up stays $11,250; Roth catch-up line is 2025 wages over $150,000
        retirementLimit: {
            standard: 24500,
            catchUp: 8000,
            max: 32500,
            superCatchUp: 11250,
            rothCatchUpWageThreshold: 150000 as number | null
        },
        iraLimit: {
            standard: 7500,
            catchUp: 1100,
            max: 8600
        },
        hsaLimit: {
            selfOnly: 4400,
            family: 8750,
            catchUp: 1000
        },
        fsaLimit: 3400,
        studentLoanInterestLimit: 2500,
        studentLoanPhaseOut: {
            joint: { phaseOutStart: 175000, phaseOutEnd: 205000 },
            other: { phaseOutStart: 85000, phaseOutEnd: 100000 }
        },
        educatorExpensesLimit: 300,
        traditionalIraDeductionLimits: {
            singleCovered: { full: 81000, phaseOutStart: 81000, phaseOutEnd: 91000 } as IRALimitSet,
            headOfHouseholdCovered: { full: 81000, phaseOutStart: 81000, phaseOutEnd: 91000 } as IRALimitSet,
            marriedBothCovered: { full: 129000, phaseOutStart: 129000, phaseOutEnd: 149000 } as IRALimitSet,
            marriedOneCovered: { full: 242000, phaseOutStart: 242000, phaseOutEnd: 252000 } as IRALimitSet,
            marriedSeparateCovered: { phaseOutStart: 0, phaseOutEnd: 10000 } as IRALimitSet
        },
        rothIraLimits: {
            single: { phaseOutStart: 153000, phaseOutEnd: 168000 },
            headOfHousehold: { phaseOutStart: 153000, phaseOutEnd: 168000 },
            marriedJointly: { phaseOutStart: 242000, phaseOutEnd: 252000 },
            marriedSeparately: { phaseOutStart: 0, phaseOutEnd: 10000 }
        }
    },
    // Sources: Rev. Proc. 2026-35 (IR-2026-133), Notice 2026-66 (IR-2026-136), Rev. Proc. 2026-24 (HSA)
    2027: {
        brackets: {
            single: [
                { rate: 0.10, min: 0, max: 12800, base: 0, formula: (amount: number) => amount * 0.10 },
                { rate: 0.12, min: 12801, max: 52025, base: 1280, formula: (amount: number) => ((amount - 12800) * 0.12) + 1280 },
                { rate: 0.22, min: 52026, max: 109125, base: 5987, formula: (amount: number) => ((amount - 52025) * 0.22) + 5987 },
                { rate: 0.24, min: 109126, max: 208325, base: 18549, formula: (amount: number) => ((amount - 109125) * 0.24) + 18549 },
                { rate: 0.32, min: 208326, max: 264550, base: 42357, formula: (amount: number) => ((amount - 208325) * 0.32) + 42357 },
                { rate: 0.35, min: 264551, max: 661375, base: 60349, formula: (amount: number) => ((amount - 264550) * 0.35) + 60349 },
                { rate: 0.37, min: 661376, max: Infinity, base: 199237.75, formula: (amount: number) => ((amount - 661375) * 0.37) + 199237.75 }
            ],
            headOfHousehold: [
                { rate: 0.10, min: 0, max: 18250, base: 0, formula: (amount: number) => amount * 0.10 },
                { rate: 0.12, min: 18251, max: 69650, base: 1825, formula: (amount: number) => ((amount - 18250) * 0.12) + 1825 },
                { rate: 0.22, min: 69651, max: 109100, base: 7993, formula: (amount: number) => ((amount - 69650) * 0.22) + 7993 },
                { rate: 0.24, min: 109101, max: 208300, base: 16672, formula: (amount: number) => ((amount - 109100) * 0.24) + 16672 },
                { rate: 0.32, min: 208301, max: 264550, base: 40480, formula: (amount: number) => ((amount - 208300) * 0.32) + 40480 },
                { rate: 0.35, min: 264551, max: 661350, base: 58480, formula: (amount: number) => ((amount - 264550) * 0.35) + 58480 },
                { rate: 0.37, min: 661351, max: Infinity, base: 197360, formula: (amount: number) => ((amount - 661350) * 0.37) + 197360 }
            ],
            marriedJointly: [
                { rate: 0.10, min: 0, max: 25600, base: 0, formula: (amount: number) => amount * 0.10 },
                { rate: 0.12, min: 25601, max: 104050, base: 2560, formula: (amount: number) => ((amount - 25600) * 0.12) + 2560 },
                { rate: 0.22, min: 104051, max: 218250, base: 11974, formula: (amount: number) => ((amount - 104050) * 0.22) + 11974 },
                { rate: 0.24, min: 218251, max: 416650, base: 37098, formula: (amount: number) => ((amount - 218250) * 0.24) + 37098 },
                { rate: 0.32, min: 416651, max: 529100, base: 84714, formula: (amount: number) => ((amount - 416650) * 0.32) + 84714 },
                { rate: 0.35, min: 529101, max: 793650, base: 120698, formula: (amount: number) => ((amount - 529100) * 0.35) + 120698 },
                { rate: 0.37, min: 793651, max: Infinity, base: 213290.50, formula: (amount: number) => ((amount - 793650) * 0.37) + 213290.50 }
            ],
            marriedSeparately: [
                { rate: 0.10, min: 0, max: 12800, base: 0, formula: (amount: number) => amount * 0.10 },
                { rate: 0.12, min: 12801, max: 52025, base: 1280, formula: (amount: number) => ((amount - 12800) * 0.12) + 1280 },
                { rate: 0.22, min: 52026, max: 109125, base: 5987, formula: (amount: number) => ((amount - 52025) * 0.22) + 5987 },
                { rate: 0.24, min: 109126, max: 208325, base: 18549, formula: (amount: number) => ((amount - 109125) * 0.24) + 18549 },
                { rate: 0.32, min: 208326, max: 264550, base: 42357, formula: (amount: number) => ((amount - 208325) * 0.32) + 42357 },
                { rate: 0.35, min: 264551, max: 396825, base: 60349, formula: (amount: number) => ((amount - 264550) * 0.35) + 60349 },
                { rate: 0.37, min: 396826, max: Infinity, base: 106645.25, formula: (amount: number) => ((amount - 396825) * 0.37) + 106645.25 }
            ]
        },
        standardDeductions: {
            single: 16600,
            headOfHousehold: 24925,
            marriedJointly: 33200,
            marriedSeparately: 16600
        },
        age65PlusDeductions: {
            single: 2100,
            headOfHousehold: 2100,
            marriedJointly: 1700,
            marriedSeparately: 1700
        },
        childTaxCredit: 2300,
        otherDependentCredit: 500,
        childCreditPhaseOut: { joint: 400000, other: 200000 },
        // Refundable portion is $1,800 for 2027 (Rev. Proc. 2026-35 §3.05)
        refundableChildCredit: { maxPerChild: 1800, earnedIncomeThreshold: 2500, rate: 0.15 },
        // 2027 Social Security wage base: $192,300 (SSA, Oct. 14, 2026)
        payroll: {
            socialSecurityRate: 0.062,
            socialSecurityWageBase: 192300,
            medicareRate: 0.0145,
            additionalMedicareRate: 0.009,
            additionalMedicareThreshold: { single: 200000, headOfHousehold: 200000, marriedJointly: 250000, marriedSeparately: 125000 }
        },
        seniorDeduction: { amount: 6000, phaseOutRate: 0.06, joint: 150000, other: 75000 },
        // Schedule 1-A amounts are fixed in the statute for 2025-2028 (not indexed)
        tipsDeduction: { max: 25000, joint: 300000, other: 150000, reductionPer1000: 100 },
        overtimeDeduction: { maxJoint: 25000, maxOther: 12500, joint: 300000, other: 150000, reductionPer1000: 100 },
        carLoanInterestDeduction: { max: 10000, joint: 200000, other: 100000, reductionPer1000: 200 },
        charitableDeduction: { joint: 2000, other: 1000 },
        // Notice 2026-66: 60-63 catch-up $11,750; Roth catch-up line is 2026 wages over $155,000
        retirementLimit: {
            standard: 25500,
            catchUp: 8500,
            max: 34000,
            superCatchUp: 11750,
            rothCatchUpWageThreshold: 155000 as number | null
        },
        iraLimit: {
            standard: 7500,
            catchUp: 1100,
            max: 8600
        },
        hsaLimit: {
            selfOnly: 4500,
            family: 9000,
            catchUp: 1000
        },
        fsaLimit: 3500,
        studentLoanInterestLimit: 2500,
        studentLoanPhaseOut: {
            joint: { phaseOutStart: 180000, phaseOutEnd: 210000 },
            other: { phaseOutStart: 90000, phaseOutEnd: 105000 }
        },
        educatorExpensesLimit: 300,
        traditionalIraDeductionLimits: {
            singleCovered: { full: 83000, phaseOutStart: 83000, phaseOutEnd: 93000 } as IRALimitSet,
            headOfHouseholdCovered: { full: 83000, phaseOutStart: 83000, phaseOutEnd: 93000 } as IRALimitSet,
            marriedBothCovered: { full: 133000, phaseOutStart: 133000, phaseOutEnd: 153000 } as IRALimitSet,
            marriedOneCovered: { full: 250000, phaseOutStart: 250000, phaseOutEnd: 260000 } as IRALimitSet,
            marriedSeparateCovered: { phaseOutStart: 0, phaseOutEnd: 10000 } as IRALimitSet
        },
        rothIraLimits: {
            single: { phaseOutStart: 158000, phaseOutEnd: 173000 },
            headOfHousehold: { phaseOutStart: 158000, phaseOutEnd: 173000 },
            marriedJointly: { phaseOutStart: 250000, phaseOutEnd: 260000 },
            marriedSeparately: { phaseOutStart: 0, phaseOutEnd: 10000 }
        }
    }
};

export type TaxYear = keyof typeof TAX_YEAR_DATA;
export type FilingStatus = 'single' | 'headOfHousehold' | 'marriedJointly' | 'marriedSeparately';

