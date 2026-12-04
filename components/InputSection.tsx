'use client'

import { useState, useMemo } from 'react'
import { useTaxCalculator } from '@/hooks/useTaxCalculator'
import { getTaxYearData, calculateMAGI, formatMoney, bracketPosition } from '@/lib/utils'
import { calculateTraditionalIRADeductible, checkRothIRAEligibility } from '@/lib/ira-calculations'
import IRAWarningModal from './IRAWarningModal'
import { STATES, isCaliforniaProvisional, type StateCode } from '@/lib/state-tax'
import { Group, MoneyRow, SwitchRow, StepperRow, SelectRow, DisclosureRow, Segmented, type SliderStop } from './ui'

interface InputSectionProps {
  calculator: ReturnType<typeof useTaxCalculator>
}

export default function InputSection({ calculator }: InputSectionProps) {
  const { inputs, updateInput, availableYears, results } = calculator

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
  const isEligibleForCatchUp = inputs.isAge50Plus || inputs.isAge65Plus
  const isSpouseEligibleForCatchUp = inputs.isSpouseAge50Plus || inputs.isSpouseAge65Plus
  
  const retirementLimit = isEligibleForCatchUp ? yearData.retirementLimit.max : yearData.retirementLimit.standard
  const iraLimit = isEligibleForCatchUp ? yearData.iraLimit.max : yearData.iraLimit.standard
  const spouseRetirementLimit = isSpouseEligibleForCatchUp ? yearData.retirementLimit.max : yearData.retirementLimit.standard
  const spouseIraLimit = isSpouseEligibleForCatchUp ? yearData.iraLimit.max : yearData.iraLimit.standard

  // Modal state
  const [showPrimaryIRAWarning, setShowPrimaryIRAWarning] = useState(false)
  const [showSpouseIRAWarning, setShowSpouseIRAWarning] = useState(false)

  // Calculate current MAGI for eligibility checks
  const currentMAGI = useMemo(() => {
    const spouseRetirement = inputs.filingStatus === 'marriedJointly' ? inputs.spouseRetirementContributions : 0
    return calculateMAGI(
      inputs.grossIncome,
      inputs.retirementContributions + spouseRetirement,
      inputs.hsaContributions,
      inputs.healthInsurancePremiums,
      inputs.fsaContributions,
      inputs.educatorExpenses
    )
  }, [
    inputs.grossIncome,
    inputs.filingStatus,
    inputs.retirementContributions,
    inputs.spouseRetirementContributions,
    inputs.hsaContributions,
    inputs.healthInsurancePremiums,
    inputs.fsaContributions,
    inputs.educatorExpenses
  ])

  // Check primary IRA eligibility
  const primaryIRAEligibility = useMemo(() => {
    if (!inputs.filingStatus) return null
    
    const deductionInfo = calculateTraditionalIRADeductible(
      currentMAGI,
      inputs.filingStatus,
      inputs.isCoveredByEmployerPlan,
      inputs.isSpouseCoveredByEmployerPlan,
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
  }, [currentMAGI, inputs.filingStatus, inputs.isCoveredByEmployerPlan, inputs.isSpouseCoveredByEmployerPlan, inputs.year, isEligibleForCatchUp])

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
      inputs.isSpouseCoveredByEmployerPlan, // Treat spouse as "primary" for this check
      inputs.isCoveredByEmployerPlan, // Treat primary as "spouse" for this check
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
  }, [currentMAGI, inputs.filingStatus, inputs.isCoveredByEmployerPlan, inputs.isSpouseCoveredByEmployerPlan, inputs.year, isSpouseEligibleForCatchUp, inputs.isSpouseAge50Plus, inputs.isSpouseAge65Plus])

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
  const hsaLimit = inputs.hsaCoverageType === 'selfOnly' ? yearData.hsaLimit.selfOnly : yearData.hsaLimit.family
  const otherDeductionsTotal = (inputs.hsaCoverageType !== 'none' ? inputs.hsaContributions : 0) + inputs.fsaContributions + inputs.healthInsurancePremiums + inputs.studentLoanInterest + inputs.educatorExpenses
  const studentLoanPhaseOut = (isJoint ? yearData.studentLoanPhaseOut.joint : yearData.studentLoanPhaseOut.other).phaseOutStart
  const [showSchedule1A, setShowSchedule1A] = useState(
    inputs.qualifiedTips > 0 || inputs.qualifiedOvertime > 0 || inputs.carLoanInterest > 0 || inputs.charitableDonations > 0
  )
  const schedule1ATotal = inputs.qualifiedTips + inputs.qualifiedOvertime + inputs.carLoanInterest + inputs.charitableDonations
  const isMFS = inputs.filingStatus === 'marriedSeparately'
  const overtimeMax = isJoint ? yearData.overtimeDeduction.maxJoint : yearData.overtimeDeduction.maxOther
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
          label="Gross income"
          detail="Per year, before any deductions"
          help="Your total annual income before any deductions. This is the starting point for the estimate."
          value={inputs.grossIncome}
          onChange={v => updateInput('grossIncome', v)}
        />
        {isJoint && (
          <MoneyRow
            label="Spouse's share"
            detail="Only affects Social Security tax"
            help="How much of the income above your spouse earns. Social Security tax stops at a yearly wage cap for each worker, so two earners can pay more of it than one earner with the same total. Leave at $0 if one of you earns it all."
            value={inputs.spouseWages}
            max={inputs.grossIncome}
            capMessage="Capped at your gross income"
            onChange={v => updateInput('spouseWages', Math.min(v, inputs.grossIncome))}
          />
        )}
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
          inputs.filingStatus !== 'marriedSeparately'
            ? <>65 or older adds an extra standard deduction and the {formatMoney(yearData.seniorDeduction.amount)} senior deduction, which phases out above {formatMoney(isJoint ? yearData.seniorDeduction.joint : yearData.seniorDeduction.other)} of income.</>
            : <>65 or older adds an extra standard deduction.</>
        }
      >
        <SwitchRow label="Age 50 or older" detail="Raises your 401(k) and IRA limits" checked={inputs.isAge50Plus} onChange={v => updateInput('isAge50Plus', v)} />
        <SwitchRow label="Age 65 or older" checked={inputs.isAge65Plus} onChange={v => updateInput('isAge65Plus', v)} />
      </Group>

      {isMarried && (
        <Group title="Spouse">
          <SwitchRow label="Spouse is 50 or older" detail="Raises your spouse's 401(k) and IRA limits" checked={inputs.isSpouseAge50Plus} onChange={v => updateInput('isSpouseAge50Plus', v)} />
          <SwitchRow label="Spouse is 65 or older" detail="Extra standard deduction for your spouse" checked={inputs.isSpouseAge65Plus} onChange={v => updateInput('isSpouseAge65Plus', v)} />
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
        footer={<>{inputs.year} limits: 401(k) {formatMoney(yearData.retirementLimit.standard)}, or {formatMoney(yearData.retirementLimit.max)} at 50+. IRA {formatMoney(yearData.iraLimit.standard)}, or {formatMoney(yearData.iraLimit.max)} at 50+. Workplace plan coverage decides whether a Traditional IRA is deductible.</>}
      >
        <SwitchRow label="Covered by a workplace plan" checked={inputs.isCoveredByEmployerPlan} onChange={v => updateInput('isCoveredByEmployerPlan', v)} />
        {isJoint && (
          <SwitchRow label="Spouse covered by a workplace plan" checked={inputs.isSpouseCoveredByEmployerPlan} onChange={v => updateInput('isSpouseCoveredByEmployerPlan', v)} />
        )}
        <MoneyRow
          label="401(k) / 403(b)"
          detail={`Up to ${formatMoney(retirementLimit)}`}
          help="Pre-tax contributions to a workplace retirement plan. They lower your taxable income dollar for dollar."
          value={inputs.retirementContributions}
          max={retirementLimit}
          slider={{ step: 100, stops: bracketStop(inputs.retirementContributions, retirementLimit) }}
          onChange={v => updateInput('retirementContributions', Math.min(v, retirementLimit))}
        />
        {isJoint && inputs.isSpouseCoveredByEmployerPlan && (
          <MoneyRow
            label="Spouse 401(k)"
            detail={`Up to ${formatMoney(spouseRetirementLimit)}`}
            help="Each spouse has their own contribution limit."
            value={inputs.spouseRetirementContributions}
            max={spouseRetirementLimit}
            slider={{ step: 100, stops: bracketStop(inputs.spouseRetirementContributions, spouseRetirementLimit) }}
            onChange={v => updateInput('spouseRetirementContributions', Math.min(v, spouseRetirementLimit))}
          />
        )}
        <MoneyRow
          label="Traditional IRA"
          detail={`Up to ${formatMoney(iraLimit)}`}
          help="Whether this is deductible depends on your income (MAGI) and on workplace plan coverage."
          value={inputs.iraContributions}
          max={iraLimit}
          slider={{ step: 50, stops: bracketStop(inputs.iraContributions, iraLimit, !inputs.isNonDeductibleIRA && !!results?.iraDeductionInfo.isFullyDeductible) }}
          onFocus={handlePrimaryIRAFocus}
          onChange={v => updateInput('iraContributions', Math.min(v, iraLimit))}
        />
        {inputs.iraContributions > 0 && (
          <SwitchRow label="Non-deductible" detail="For a backdoor Roth" checked={inputs.isNonDeductibleIRA} onChange={v => updateInput('isNonDeductibleIRA', v)} />
        )}
        {isJoint && (
          <MoneyRow
            label="Spouse IRA"
            detail={`Up to ${formatMoney(spouseIraLimit)}`}
            help="Each spouse has their own limit and deduction eligibility."
            value={inputs.spouseIraContributions}
            max={spouseIraLimit}
            slider={{ step: 50, stops: bracketStop(inputs.spouseIraContributions, spouseIraLimit, !inputs.isSpouseNonDeductibleIRA && !!results?.spouseIraDeductionInfo?.isFullyDeductible) }}
            onFocus={handleSpouseIRAFocus}
            onChange={v => updateInput('spouseIraContributions', Math.min(v, spouseIraLimit))}
          />
        )}
        {isJoint && inputs.spouseIraContributions > 0 && (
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
                detail={`Up to ${formatMoney(hsaLimit)}`}
                value={inputs.hsaContributions}
                max={hsaLimit}
                slider={{ step: 50, stops: bracketStop(inputs.hsaContributions, hsaLimit) }}
                onChange={v => updateInput('hsaContributions', Math.min(v, hsaLimit))}
              />
            )}
            <MoneyRow
              label="FSA"
              detail={`Up to ${formatMoney(yearData.fsaLimit)}`}
              value={inputs.fsaContributions}
              max={yearData.fsaLimit}
              onChange={v => updateInput('fsaContributions', Math.min(v, yearData.fsaLimit))}
            />
            <MoneyRow
              label="Health premiums"
              detail="Pre-tax, through your employer"
              value={inputs.healthInsurancePremiums}
              onChange={v => updateInput('healthInsurancePremiums', v)}
            />
            <MoneyRow
              label="Student loan interest"
              detail={`Up to ${formatMoney(yearData.studentLoanInterestLimit)}`}
              value={inputs.studentLoanInterest}
              max={yearData.studentLoanInterestLimit}
              onChange={v => updateInput('studentLoanInterest', Math.min(v, yearData.studentLoanInterestLimit))}
            />
            <MoneyRow
              label="Educator expenses"
              detail={`Up to ${formatMoney(yearData.educatorExpensesLimit)}, K–12 classroom supplies`}
              value={inputs.educatorExpenses}
              max={yearData.educatorExpensesLimit}
              onChange={v => updateInput('educatorExpenses', Math.min(v, yearData.educatorExpensesLimit))}
            />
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
              detail={`Up to ${formatMoney(yearData.tipsDeduction.max)}, part of income above`}
              help="Tips from a job on the IRS tipped-occupations list, already included in your gross income."
              value={inputs.qualifiedTips}
              max={inputs.grossIncome}
              capMessage="Capped at your gross income"
              onChange={v => {
                const tips = Math.min(v, inputs.grossIncome)
                updateInput('qualifiedTips', tips)
                updateInput('qualifiedOvertime', Math.min(inputs.qualifiedOvertime, inputs.grossIncome - tips))
              }}
            />
            <MoneyRow
              label="Overtime premium"
              detail={`Up to ${formatMoney(overtimeMax)}, the extra “half” only`}
              help="Only the extra half of time-and-a-half pay (the part above your regular rate), already included in your gross income."
              value={inputs.qualifiedOvertime}
              max={Math.max(0, inputs.grossIncome - inputs.qualifiedTips)}
              capMessage="Capped at your income not already counted as tips"
              onChange={v => updateInput('qualifiedOvertime', Math.min(v, inputs.grossIncome - inputs.qualifiedTips))}
            />
            <MoneyRow
              label="Car loan interest"
              detail={`Up to ${formatMoney(yearData.carLoanInterestDeduction.max)}, new US-assembled vehicle`}
              help="Interest on a loan taken out after 2024 for a new car, SUV, van, pickup or motorcycle assembled in the US, for personal use."
              value={inputs.carLoanInterest}
              onChange={v => updateInput('carLoanInterest', v)}
            />
            <MoneyRow
              label="Cash to charity"
              detail={charityMax > 0 ? `Up to ${formatMoney(charityMax)} without itemizing` : 'Not deductible without itemizing in 2025'}
              help="Cash gifts to qualifying charities (not donor-advised funds). Starting in 2026 you can deduct some without itemizing."
              value={inputs.charitableDonations}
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
