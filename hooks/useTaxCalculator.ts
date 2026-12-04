'use client'

import { useState, useMemo } from 'react';
import { type FilingStatus } from '@/lib/data';
import { getCurrentTaxYear, getAvailableYears } from '@/lib/utils';
import {
    calculateTax,
    estimateTaxSavings,
    iraCompensation,
    type TaxCalculationResult,
    type TaxInputs
} from '@/lib/tax-calculations';
import { calculateIRAContributionRecommendations } from '@/lib/ira-calculations';
import { ageFlags, isCoveredByPlan, isSpouseCoveredByPlan, normalizeInputs } from '@/lib/limits';

export interface TaxCalculatorInputs extends Omit<TaxInputs, 'filingStatus'> {
    filingStatus: FilingStatus | '';
}

type IRARecommendation = ReturnType<typeof calculateIRAContributionRecommendations> & {
    /** Tax saved by putting recommendedTrad in a Traditional IRA instead of nothing */
    estimatedTaxSavings: number;
};

export interface TaxCalculatorState {
    inputs: TaxCalculatorInputs;
    results: TaxCalculationResult | null;
    iraRecommendations: IRARecommendation | null;
    spouseIraRecommendations: IRARecommendation | null;
}

const defaultInputs: TaxCalculatorInputs = {
    year: getCurrentTaxYear(),
    filingStatus: '',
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
    isRenter: false,
};

export function useTaxCalculator() {
    const [inputs, setInputs] = useState<TaxCalculatorInputs>(defaultInputs);

    /**
     * What the calculation uses: the form values inside current limits, with fields hidden
     * for this filing status or coverage cleared. `inputs` keeps what was typed, so turning
     * a switch back on (or changing the year back) restores it.
     */
    const values = useMemo<TaxInputs>(
        () => normalizeInputs({ ...inputs, filingStatus: inputs.filingStatus || 'single' }),
        [inputs]
    );

    const taxInputs = useMemo<TaxInputs | null>(() => {
        if (!inputs.filingStatus || values.grossIncome + values.pensionIncome + values.socialSecurityBenefits === 0) return null;
        return values;
    }, [inputs.filingStatus, values]);

    const results = useMemo<TaxCalculationResult | null>(() => {
        if (!taxInputs) return null;
        try {
            return calculateTax(taxInputs);
        } catch (error) {
            console.error('Tax calculation error:', error);
            return null;
        }
    }, [taxInputs]);

    const iraRecommendations = useMemo<IRARecommendation | null>(() => {
        if (!results || !taxInputs) return null;

        const rec = calculateIRAContributionRecommendations(
            results.magi,
            taxInputs.filingStatus,
            isCoveredByPlan(taxInputs),
            isSpouseCoveredByPlan(taxInputs),
            taxInputs.year,
            ageFlags(taxInputs.ageGroup).isAge50Plus,
            taxInputs.iraContributions,
            iraCompensation(taxInputs)
        );
        const savings = estimateTaxSavings({ ...taxInputs, iraContributions: 0 }, 0, rec.recommendedTrad);
        return { ...rec, estimatedTaxSavings: savings.taxSavings };
    }, [results, taxInputs]);

    const spouseIraRecommendations = useMemo<IRARecommendation | null>(() => {
        if (!results || !taxInputs || taxInputs.filingStatus !== 'marriedJointly') return null;

        // Spousal IRA: the couple's compensation, less what your own IRA plan uses
        const yours = iraRecommendations?.globalLimit ?? 0;
        const spouseCompensation = Math.max(0, iraCompensation(taxInputs) - Math.max(yours, taxInputs.iraContributions));

        const rec = calculateIRAContributionRecommendations(
            results.magi,
            taxInputs.filingStatus,
            isSpouseCoveredByPlan(taxInputs),
            isCoveredByPlan(taxInputs),
            taxInputs.year,
            ageFlags(taxInputs.spouseAgeGroup).isAge50Plus,
            taxInputs.spouseIraContributions,
            spouseCompensation
        );
        const savings = estimateTaxSavings({ ...taxInputs, spouseIraContributions: 0 }, 0, 0, rec.recommendedTrad);
        return { ...rec, estimatedTaxSavings: savings.taxSavings };
    }, [results, taxInputs, iraRecommendations]);

    const updateInput = <K extends keyof TaxCalculatorInputs>(
        key: K,
        value: TaxCalculatorInputs[K]
    ) => {
        setInputs(prev => ({ ...prev, [key]: value }));
    };

    const resetInputs = () => {
        setInputs(defaultInputs);
    };

    return {
        inputs,
        values,
        results,
        iraRecommendations,
        spouseIraRecommendations,
        updateInput,
        resetInputs,
        availableYears: getAvailableYears(),
    };
}
