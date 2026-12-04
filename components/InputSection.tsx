'use client'

import { useState, useMemo } from 'react'
import { useTaxCalculator } from '@/hooks/useTaxCalculator'
import { getTaxYearData, formatMoney, bracketPosition } from '@/lib/utils'
import { calculateTraditionalIRADeductible, checkRothIRAEligibility } from '@/lib/ira-calculations'
import { ageFlags, contributionLimits, isCoveredByPlan, isSpouseCoveredByPlan, type AgeGroup } from '@/lib/limits'
import { iraCompensation } from '@/lib/tax-calculations'
import IRAWarningModal from './IRAWarningModal'
import { STATES, isCaliforniaProvisional, type StateCode } from '@/lib/state-tax'
import { Group, MoneyRow, SwitchRow, StepperRow, SelectRow, DisclosureRow, Segmented, type SliderStop } from './ui'

interface InputSectionProps {
  calculator: ReturnType<typeof useTaxCalculator>
}

/** Age on December 31, in the groups the limits change at (64 is listed so nobody has to guess) */
const AGE_OPTIONS: { value: AgeGroup; label: string }[] = [
  { value: 'under50', label: 'Under 50' },
  { value: '50to54', label: '50 to 54' },
  { value: '55to59', label: '55 to 59' },
  { value: '60to63', label: '60 to 63' },
  { value: '64', label: '64' },
  { value: '65plus', label: '65 or older' },
]

export default function InputSection({ calculator }: InputSectionProps) {
  // `inputs` is what was typed; `values` is what the estimate uses (inside current limits,
  // hidden fields cleared). Amount fields show `values`, so a lowered limit shows at once.
  const { inputs, values, updateInput, availableYears, results } = calculator

  /**
   * Slider stop at the contribution that drops taxable income to the top of the next
   * lower bracket. Pre-tax money lowers taxable income dollar for dollar, so the
   * taxable income with nothing contributed here is today's plus this contribution.
   */
  const bracketStop = (current: number, max: number, eligible = true): SliderStop[] => {
    if (!eligible || !results || !inputs.filingStatus || results.taxableIncome <= 0) return []
    const withoutIt = results.taxableIncome + current
    const pos = bracketPosition(withoutIt, inputs.filingStatus, inputs.year)
    if (pos.previousRatePercent === null) return []
    const amount = Math.ceil(withoutIt - pos.lower)
    return amount > 0 && amount < max ? [{ value: amount, label: `${pos.previousRatePercent}% bracket` }] : []
  }
  const yearData = getTaxYearData(inputs.year)
  const limits = contributionLimits(values)
  const isEligibleForCatchUp = ageFlags(values.ageGroup).isAge50Plus
  const isSpouseEligibleForCatchUp = ageFlags(values.spouseAgeGroup).isAge50Plus
  const retirementLimit = limits.retirement
  const iraLimit = limits.ira
  const spouseRetirementLimit = limits.spouseRetirement
  const spouseIraLimit = limits.spouseIra

  // Putting money in a 401(k) makes you covered by a workplace plan, so those switches lock on
  const youCovered = isCoveredByPlan(values)
  const spouseCovered = isSpouseCoveredByPlan(values)
  const has401k = values.retirementContributions > 0
  const spouseHas401k = values.spouseRetirementContributions > 0
  // From 2026 a catch-up has to be Roth if last year's pay from the employer was over the line
  const rothThreshold = limits.rothCatchUpWageThreshold
  const catchUp = Math.max(0, values.retirementContributions - yearData.retirementLimit.standard)
  const spouseCatchUp = Math.max(0, values.spouseRetirementContributions - yearData.retirementLimit.standard)

  // Modal state
  const [showPrimaryIRAWarning, setShowPrimaryIRAWarning] = useState(false)
  const [showSpouseIRAWarning, setShowSpouseIRAWarning] = useState(false)

  // MAGI for the eligibility checks: the estimate's, which already reflects pre-tax and Roth amounts
  const currentMAGI = results?.magi ?? 0

  // Check primary IRA eligibility
  const primaryIRAEligibility = useMemo(() => {
    if (!inputs.filingStatus) return null

    const deductionInfo = calculateTraditionalIRADeductible(
      currentMAGI,
      inputs.filingStatus,
      youCovered,
      spouseCovered,
      0, // Check with $0 contribution
      inputs.year,
      isEligibleForCatchUp
    )
    
    const rothEligibility = checkRothIRAEligibility(
      currentMAGI,
      inputs.filingStatus,
      inputs.year,
      isEligibleForCatchUp
    )

    return {
      deductionInfo,
      rothEligible: rothEligibility.isEligible
    }
  }, [currentMAGI, inputs.filingStatus, youCovered, spouseCovered, inputs.year, isEligibleForCatchUp])

  // Check spouse IRA eligibility (for married filing jointly)
  // IRS rules: Each spouse has individual limits based on their own coverage
  // - If spouse is covered: uses $126k-$146k range (marriedBothCovered)
  // - If spouse is NOT covered but primary IS: uses $236k-$246k range (marriedOneCovered)
  // - If neither is covered: fully deductible (no limits)
  const spouseIRAEligibility = useMemo(() => {
    if (inputs.filingStatus !== 'marriedJointly') return null
    
    // To check spouse eligibility, we need to swap the perspective:
    // Pass spouse coverage as the "primary" coverage to get spouse's limits
    // If spouse is covered: pass isCoveredByEmployerPlan=true → uses marriedBothCovered
    // If spouse is NOT covered but primary IS: pass isCoveredByEmployerPlan=false, isSpouseCoveredByEmployerPlan=true → uses marriedOneCovered
    // If neither covered: both false → fully deductible
    
    const deductionInfo = calculateTraditionalIRADeductible(
      currentMAGI,
      inputs.filingStatus,
      spouseCovered, // Treat spouse as "primary" for this check
      youCovered, // Treat primary as "spouse" for this check
      0, // Check with $0 contribution
      inputs.year,
      isSpouseEligibleForCatchUp
    )
    
    const rothEligibility = checkRothIRAEligibility(
      currentMAGI,
      inputs.filingStatus,
      inputs.year,
      isSpouseEligibleForCatchUp
    )

    return {
      deductionInfo,
      rothEligible: rothEligibility.isEligible
    }
  }, [currentMAGI, inputs.filingStatus, youCovered, spouseCovered, inputs.year, isSpouseEligibleForCatchUp])

  // Handle primary IRA input focus
  const handlePrimaryIRAFocus = () => {
    // Don't show if:
    // 1. Non-deductible checkbox is already checked (user already knows)
    // 2. Not fully non-deductible (partial phase-out - show different message)
    // 3. No filing status selected
    // 4. No eligibility calculated
    if (
      inputs.isNonDeductibleIRA ||
      !primaryIRAEligibility ||
      !inputs.filingStatus ||
      primaryIRAEligibility.deductionInfo.isPartiallyDeductible ||
      !primaryIRAEligibility.deductionInfo.isNonDeductible
    ) {
      return
    }
    
    setShowPrimaryIRAWarning(true)
  }

  // Handle spouse IRA input focus
  const handleSpouseIRAFocus = () => {
    // Don't show if:
    // 1. Non-deductible checkbox is already checked (user already knows)
    // 2. Not fully non-deductible (partial phase-out - show different message)
    // 3. Not married filing jointly
    // 4. No spouse eligibility calculated
    if (
      inputs.isSpouseNonDeductibleIRA ||
      !spouseIRAEligibility ||
      inputs.filingStatus !== 'marriedJointly' ||
      spouseIRAEligibility.deductionInfo.isPartiallyDeductible ||
      !spouseIRAEligibility.deductionInfo.isNonDeductible
    ) {
      return
    }
    
    setShowSpouseIRAWarning(true)
  }

  // Handle modal actions
  const handleClearPrimaryInput = () => {
    updateInput('iraContributions', 0)
    setShowPrimaryIRAWarning(false)
  }

  const handleClearSpouseInput = () => {
    updateInput('spouseIraContributions', 0)
    setShowSpouseIRAWarning(false)
  }

  // Handle "Continue Anyway" - mark as non-deductible and close
  const handleContinuePrimary = () => {
    // When user clicks "Enter Non-Deductible Contribution", 
    // automatically check the non-deductible checkbox
    updateInput('isNonDeductibleIRA', true)
    setShowPrimaryIRAWarning(false)
  }

  const handleContinueSpouse = () => {
    // When user clicks "Enter Non-Deductible Contribution", 
    // automatically check the non-deductible checkbox
    updateInput('isSpouseNonDeductibleIRA', true)
    setShowSpouseIRAWarning(false)
  }

  const [showOtherDeductions, setShowOtherDeductions] = useState(
    inputs.hsaCoverageType !== 'none' || inputs.fsaContributions > 0 || inputs.healthInsurancePremiums > 0 || inputs.studentLoanInterest > 0 || inputs.educatorExpenses > 0
  )
  const isMarried = inputs.filingStatus === 'marriedJointly' || inputs.filingStatus === 'marriedSeparately'
  const isJoint = inputs.filingStatus === 'marriedJointly'
  const hsaLimit = limits.hsa
  const hsaBase = inputs.hsaCoverageType === 'selfOnly' ? yearData.hsaLimit.selfOnly : yearData.hsaLimit.family
  const otherDeductionsTotal = values.hsaContributions + values.fsaContributions + values.spouseFsaContributions +
    values.healthInsurancePremiums + values.studentLoanInterest + values.educatorExpenses + values.spouseEducatorExpenses
  const studentLoanPhaseOut = (isJoint ? yearData.studentLoanPhaseOut.joint : yearData.studentLoanPhaseOut.other).phaseOutStart
  const [showSchedule1A, setShowSchedule1A] = useState(
    inputs.qualifiedTips > 0 || inputs.qualifiedOvertime > 0 || inputs.carLoanInterest > 0 || inputs.charitableDonations > 0
  )
  const schedule1ATotal = values.qualifiedTips + values.qualifiedOvertime + values.carLoanInterest + values.charitableDonations
  const isMFS = inputs.filingStatus === 'marriedSeparately'
  const overtimeMax = isJoint ? yearData.overtimeDeduction.maxJoint : yearData.overtimeDeduction.maxOther
  // A 401(k) comes out of your own pay, and an IRA needs pay from work: pensions and Social Security don't count
  const hasOwnWages = values.grossIncome - (isJoint ? values.spouseWages : 0) > 0
  const hasCompensation = iraCompensation(values) > 0
  const charityMax = isJoint ? yearData.charitableDeduction.joint : yearData.charitableDeduction.other

  return (
    <div className="space-y-8">
      <Segmented
        ariaLabel="Tax year"
        options={availableYears.map(y => ({ value: y, label: String(y) }))}
        value={inputs.year}
        onChange={y => updateInput('year', y as any)}
      />

      <Group title="Income">
        <SelectRow
          label="Filing status"
          placeholder="Choose"
          value={inputs.filingStatus}
          onChange={v => updateInput('filingStatus', v as any)}
          options={[
            { value: 'single', label: 'Single' },
            { value: 'headOfHousehold', label: 'Head of household' },
            { value: 'marriedJointly', label: 'Married, filing jointly' },
            { value: 'marriedSeparately', label: 'Married, filing separately' },
          ]}
        />
        <MoneyRow
          label="Wages"
          detail="Pay from work, before any deductions"
          help={`Salary, hourly pay, tips and bonuses for the year, before anything comes out (W-2 wages${isJoint ? ', both of you together' : ''}). Pensions and Social Security go in their own fields below.`}
          value={inputs.grossIncome}
          onChange={v => updateInput('grossIncome', v)}
        />
        {isJoint && (
          <MoneyRow
            label="Spouse's share"
            detail="Only affects Social Security tax"
            help="How much of the wages above your spouse earns. Social Security tax stops at a yearly wage cap for each worker, so two earners can pay more of it than one earner with the same total. Leave at $0 if one of you earns it all."
            value={values.spouseWages}
            max={inputs.grossIncome}
            capMessage="Capped at the wages above"
            onChange={v => updateInput('spouseWages', Math.min(v, inputs.grossIncome))}
          />
        )}
        <MoneyRow
          label="Pensions and IRA withdrawals"
          detail="The taxable amount, per year"
          help={`Pensions, annuities, and withdrawals from a traditional IRA or 401(k), required minimum distributions included (the taxable amount on Form 1099-R${isJoint ? ', both of you together' : ''}). They're taxed as income but aren't wages: no Social Security or Medicare tax, and they don't count as pay for an IRA. Leave out qualified Roth withdrawals, which aren't taxed. Withdrawals before age 59½ can owe a 10% penalty that isn't included here.`}
          value={inputs.pensionIncome}
          onChange={v => updateInput('pensionIncome', v)}
        />
        <MoneyRow
          label="Social Security"
          detail="Benefits for the year"
          help={`Total benefits before Medicare premiums come out (box 5 of Form SSA-1099${isJoint ? ', both of you together' : ''}). Up to 85% is taxed federally, depending on your other income. California doesn't tax Social Security.${isMFS ? ' On a separate return this assumes you lived with your spouse at some point in the year. If you lived apart all year, less of it is taxed.' : ''}`}
          value={inputs.socialSecurityBenefits}
          onChange={v => updateInput('socialSecurityBenefits', v)}
        />
      </Group>

      <Group
        title="State"
        footer={inputs.state === 'CA' && isCaliforniaProvisional(inputs.year)
          ? `California hasn't published ${inputs.year} brackets yet, so this uses the latest published ones.`
          : undefined}
      >
        <SelectRow
          label="State"
          value={inputs.state}
          onChange={v => {
            updateInput('state', v as StateCode)
            if (v === 'none') updateInput('isRenter', false)
          }}
          options={STATES.map(s => ({ value: s.code, label: s.code === 'none' ? 'None or not listed' : s.name }))}
        />
        {inputs.state === 'CA' && (
          <SwitchRow label="I rent my home" detail="California renter's credit" checked={inputs.isRenter} onChange={v => updateInput('isRenter', v)} />
        )}
      </Group>

      <Group
        title="About you"
        footer={
          <>
            Your age on December 31. 50 or older raises the 401(k) and IRA limits, 55 or older the HSA limit, and 60 to 63 gets a bigger 401(k) catch-up.{' '}
            {inputs.filingStatus !== 'marriedSeparately'
              ? <>65 or older adds an extra standard deduction and the {formatMoney(yearData.seniorDeduction.amount)} senior deduction, which phases out above {formatMoney(isJoint ? yearData.seniorDeduction.joint : yearData.seniorDeduction.other)} of income.</>
              : <>65 or older adds an extra standard deduction.</>}
          </>
        }
      >
        <SelectRow label="Age on Dec 31" value={inputs.ageGroup} onChange={v => updateInput('ageGroup', v)} options={AGE_OPTIONS} />
      </Group>

      {/* A spouse's age only changes a joint return (their limits and the 65+ amounts) */}
      {isJoint && (
        <Group title="Spouse">
          <SelectRow label="Spouse's age on Dec 31" value={inputs.spouseAgeGroup} onChange={v => updateInput('spouseAgeGroup', v)} options={AGE_OPTIONS} />
        </Group>
      )}

      <Group title="Dependents">
        <StepperRow
          label="Children under 17"
          detail={`${formatMoney(yearData.childTaxCredit)} credit each`}
          value={inputs.numChildren}
          onChange={v => updateInput('numChildren', v)}
        />
        <StepperRow
          label="Other dependents"
          detail={`${formatMoney(yearData.otherDependentCredit)} credit each, e.g. older children or relatives`}
          value={inputs.numOtherDependents}
          onChange={v => updateInput('numOtherDependents', v)}
        />
      </Group>

      <Group
        title="Retirement"
        footer={<>{inputs.year} limits: 401(k) {formatMoney(yearData.retirementLimit.standard)}, {formatMoney(yearData.retirementLimit.max)} at 50+, or {formatMoney(yearData.retirementLimit.standard + yearData.retirementLimit.superCatchUp)} at 60 to 63. IRA {formatMoney(yearData.iraLimit.standard)}, or {formatMoney(yearData.iraLimit.max)} at 50+. Workplace plan coverage decides whether a Traditional IRA is deductible, and putting money in a 401(k) counts as coverage.</>}
      >
        <SwitchRow
          label="Covered by a workplace plan"
          detail={has401k ? 'Yes, because you put money in a 401(k)' : undefined}
          checked={youCovered}
          disabled={has401k}
          onChange={v => updateInput('isCoveredByEmployerPlan', v)}
        />
        {isMarried && (
          <SwitchRow
            label="Spouse covered by a workplace plan"
            detail={spouseHas401k
              ? 'Yes, because your spouse puts money in a 401(k)'
              : !isJoint ? 'Sets your IRA deduction limit on a separate return' : undefined}
            checked={spouseCovered}
            disabled={spouseHas401k}
            onChange={v => updateInput('isSpouseCoveredByEmployerPlan', v)}
          />
        )}
        <MoneyRow
          label="401(k) / 403(b)"
          detail={hasOwnWages || !results ? `Up to ${formatMoney(retirementLimit)}` : 'Only from your own wages'}
          help="Contributions to a workplace retirement plan. Pre-tax ones lower your taxable income dollar for dollar."
          value={values.retirementContributions}
          max={retirementLimit}
          slider={{ step: 100, stops: bracketStop(Math.min(values.retirementContributions, limits.retirementPreTax), limits.retirementPreTax, hasOwnWages) }}
          onChange={v => updateInput('retirementContributions', Math.min(v, retirementLimit))}
        />
        {rothThreshold !== null && catchUp > 0 && (
          <SwitchRow
            label={`Paid over ${formatMoney(rothThreshold)} last year`}
            detail={values.isHighEarnerLastYear
              ? `By this employer, so your ${formatMoney(catchUp)} catch-up goes in as Roth: taxed now, not deducted`
              : 'By this employer. If so, your catch-up has to go in as Roth, so it doesn’t lower your tax.'}
            checked={values.isHighEarnerLastYear}
            onChange={v => updateInput('isHighEarnerLastYear', v)}
          />
        )}
        {isJoint && values.isSpouseCoveredByEmployerPlan && (
          <MoneyRow
            label="Spouse 401(k)"
            detail={`Up to ${formatMoney(spouseRetirementLimit)}`}
            help="Each spouse has their own contribution limit."
            value={values.spouseRetirementContributions}
            max={spouseRetirementLimit}
            slider={{ step: 100, stops: bracketStop(Math.min(values.spouseRetirementContributions, limits.spouseRetirementPreTax), limits.spouseRetirementPreTax, values.spouseWages > 0) }}
            onChange={v => updateInput('spouseRetirementContributions', Math.min(v, spouseRetirementLimit))}
          />
        )}
        {isJoint && rothThreshold !== null && spouseCatchUp > 0 && (
          <SwitchRow
            label={`Spouse paid over ${formatMoney(rothThreshold)} last year`}
            detail={values.isSpouseHighEarnerLastYear
              ? `By their employer, so their ${formatMoney(spouseCatchUp)} catch-up goes in as Roth: taxed now, not deducted`
              : 'By their employer. If so, their catch-up has to go in as Roth, so it doesn’t lower your tax.'}
            checked={values.isSpouseHighEarnerLastYear}
            onChange={v => updateInput('isSpouseHighEarnerLastYear', v)}
          />
        )}
        <MoneyRow
          label="Traditional IRA"
          detail={hasCompensation || !results ? `Up to ${formatMoney(iraLimit)}` : 'Needs earned income (wages)'}
          help="Whether this is deductible depends on your income (MAGI) and on workplace plan coverage."
          value={values.iraContributions}
          max={iraLimit}
          slider={{ step: 50, stops: bracketStop(values.iraContributions, iraLimit, hasCompensation && !inputs.isNonDeductibleIRA && !!results?.iraDeductionInfo.isFullyDeductible) }}
          onFocus={handlePrimaryIRAFocus}
          onChange={v => updateInput('iraContributions', Math.min(v, iraLimit))}
        />
        {values.iraContributions > 0 && (
          <SwitchRow label="Non-deductible" detail="For a backdoor Roth" checked={inputs.isNonDeductibleIRA} onChange={v => updateInput('isNonDeductibleIRA', v)} />
        )}
        {isJoint && (
          <MoneyRow
            label="Spouse IRA"
            detail={`Up to ${formatMoney(spouseIraLimit)}`}
            help="Each spouse has their own limit and deduction eligibility."
            value={values.spouseIraContributions}
            max={spouseIraLimit}
            slider={{ step: 50, stops: bracketStop(values.spouseIraContributions, spouseIraLimit, hasCompensation && !inputs.isSpouseNonDeductibleIRA && !!results?.spouseIraDeductionInfo?.isFullyDeductible) }}
            onFocus={handleSpouseIRAFocus}
            onChange={v => updateInput('spouseIraContributions', Math.min(v, spouseIraLimit))}
          />
        )}
        {isJoint && values.spouseIraContributions > 0 && (
          <SwitchRow label="Spouse IRA non-deductible" detail="For a backdoor Roth" checked={inputs.isSpouseNonDeductibleIRA} onChange={v => updateInput('isSpouseNonDeductibleIRA', v)} />
        )}
      </Group>

      <Group
        title="Other deductions"
        footer={showOtherDeductions ? (
          inputs.filingStatus === 'marriedSeparately'
            ? 'Student loan interest is not deductible when married filing separately.'
            : `Student loan interest phases out above ${formatMoney(studentLoanPhaseOut)} of income.`
        ) : undefined}
      >
        <DisclosureRow
          label="HSA, FSA and more"
          detail={!showOtherDeductions && otherDeductionsTotal > 0 ? formatMoney(otherDeductionsTotal) : undefined}
          open={showOtherDeductions}
          onToggle={() => setShowOtherDeductions(v => !v)}
        />
        {showOtherDeductions && (
          <>
            <SelectRow
              label="HSA coverage"
              value={inputs.hsaCoverageType}
              onChange={v => updateInput('hsaCoverageType', v as any)}
              options={[
                { value: 'none', label: 'None' },
                { value: 'selfOnly', label: 'Self-only' },
                { value: 'family', label: 'Family' },
              ]}
            />
            {inputs.hsaCoverageType !== 'none' && (
              <MoneyRow
                label="HSA"
                detail={`Up to ${formatMoney(hsaLimit)}${hsaLimit > hsaBase ? ', with the 55+ catch-up' : ''}`}
                help="The catch-up adds $1,000 for each person 55 or older on the plan. A spouse's catch-up goes in their own HSA."
                value={values.hsaContributions}
                max={hsaLimit}
                slider={{ step: 50, stops: bracketStop(values.hsaContributions, hsaLimit) }}
                onChange={v => updateInput('hsaContributions', Math.min(v, hsaLimit))}
              />
            )}
            <MoneyRow
              label="FSA"
              detail={`Up to ${formatMoney(limits.fsa)}${isJoint ? ', through your employer' : ''}`}
              value={values.fsaContributions}
              max={limits.fsa}
              onChange={v => updateInput('fsaContributions', Math.min(v, limits.fsa))}
            />
            {isJoint && (
              <MoneyRow
                label="Spouse FSA"
                detail={`Up to ${formatMoney(limits.fsa)}, through their employer`}
                help="Each spouse can put up to the limit in a health FSA through their own employer."
                value={values.spouseFsaContributions}
                max={limits.fsa}
                onChange={v => updateInput('spouseFsaContributions', Math.min(v, limits.fsa))}
              />
            )}
            <MoneyRow
              label="Health premiums"
              detail="Pre-tax, through your employer"
              value={values.healthInsurancePremiums}
              onChange={v => updateInput('healthInsurancePremiums', v)}
            />
            <MoneyRow
              label="Student loan interest"
              detail={`Up to ${formatMoney(yearData.studentLoanInterestLimit)}`}
              value={values.studentLoanInterest}
              max={yearData.studentLoanInterestLimit}
              onChange={v => updateInput('studentLoanInterest', Math.min(v, yearData.studentLoanInterestLimit))}
            />
            <MoneyRow
              label="Educator expenses"
              detail={`Up to ${formatMoney(limits.educator)}, K–12 classroom supplies`}
              value={values.educatorExpenses}
              max={limits.educator}
              onChange={v => updateInput('educatorExpenses', Math.min(v, limits.educator))}
            />
            {isJoint && (
              <MoneyRow
                label="Spouse educator expenses"
                detail={`Up to ${formatMoney(limits.educator)} if your spouse teaches K–12 too`}
                value={values.spouseEducatorExpenses}
                max={limits.educator}
                onChange={v => updateInput('spouseEducatorExpenses', Math.min(v, limits.educator))}
              />
            )}
          </>
        )}
      </Group>

      <Group
        title="Tips, overtime and more"
        footer={showSchedule1A ? (
          <>
            {isMFS ? 'Tips and overtime can’t be deducted when married filing separately. ' : ''}
            Tips and overtime phase out above {formatMoney(isJoint ? yearData.tipsDeduction.joint : yearData.tipsDeduction.other)} of income, car loan interest above {formatMoney(isJoint ? yearData.carLoanInterestDeduction.joint : yearData.carLoanInterestDeduction.other)}.
            {inputs.state === 'CA' ? ' California doesn’t allow these; they lower federal tax only.' : ''}
          </>
        ) : undefined}
      >
        <DisclosureRow
          label="Tips, overtime, car loan, charity"
          detail={!showSchedule1A && schedule1ATotal > 0 ? formatMoney(schedule1ATotal) : undefined}
          open={showSchedule1A}
          onToggle={() => setShowSchedule1A(v => !v)}
        />
        {showSchedule1A && (
          <>
            <MoneyRow
              label="Tips"
              detail={`Up to ${formatMoney(yearData.tipsDeduction.max)}, part of wages above`}
              help="Tips from a job on the IRS tipped-occupations list, already included in your wages."
              value={values.qualifiedTips}
              max={inputs.grossIncome}
              capMessage="Capped at your wages"
              onChange={v => {
                const tips = Math.min(v, inputs.grossIncome)
                updateInput('qualifiedTips', tips)
                updateInput('qualifiedOvertime', Math.min(inputs.qualifiedOvertime, inputs.grossIncome - tips))
              }}
            />
            <MoneyRow
              label="Overtime premium"
              detail={`Up to ${formatMoney(overtimeMax)}, the extra “half” only`}
              help="Only the extra half of time-and-a-half pay (the part above your regular rate), already included in your wages."
              value={values.qualifiedOvertime}
              max={Math.max(0, inputs.grossIncome - inputs.qualifiedTips)}
              capMessage="Capped at your wages not already counted as tips"
              onChange={v => updateInput('qualifiedOvertime', Math.min(v, inputs.grossIncome - inputs.qualifiedTips))}
            />
            <MoneyRow
              label="Car loan interest"
              detail={`Up to ${formatMoney(yearData.carLoanInterestDeduction.max)}, new US-assembled vehicle`}
              help="Interest on a loan taken out after 2024 for a new car, SUV, van, pickup or motorcycle assembled in the US, for personal use."
              value={values.carLoanInterest}
              onChange={v => updateInput('carLoanInterest', v)}
            />
            <MoneyRow
              label="Cash to charity"
              detail={charityMax > 0 ? `Up to ${formatMoney(charityMax)} without itemizing` : 'Not deductible without itemizing in 2025'}
              help="Cash gifts to qualifying charities (not donor-advised funds). Starting in 2026 you can deduct some without itemizing."
              value={values.charitableDonations}
              onChange={v => updateInput('charitableDonations', v)}
            />
          </>
        )}
      </Group>

      {primaryIRAEligibility && (
        <IRAWarningModal
          isOpen={showPrimaryIRAWarning}
          onClose={handleContinuePrimary}
          onClearInput={handleClearPrimaryInput}
          isSpouse={false}
          magi={currentMAGI}
          rothEligible={primaryIRAEligibility.rothEligible}
        />
      )}

      {spouseIRAEligibility && isJoint && (
        <IRAWarningModal
          isOpen={showSpouseIRAWarning}
          onClose={handleContinueSpouse}
          onClearInput={handleClearSpouseInput}
          isSpouse={true}
          magi={currentMAGI}
          rothEligible={spouseIRAEligibility.rothEligible}
        />
      )}
    </div>
  )
}
