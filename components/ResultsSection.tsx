'use client'

import { useState } from 'react'
import { useTaxCalculator } from '@/hooks/useTaxCalculator'
import { formatMoney, formatPercentage, calculateTaxBracketBreakdown, bracketPosition, type BracketPosition } from '@/lib/utils'
import { CALIFORNIA_DATA, isCaliforniaProvisional, californiaBracketBreakdown } from '@/lib/state-tax'
import { iraCoaching } from '@/lib/ira-calculations'
import type { TaxYear } from '@/lib/data'
import { Group, ValueRow, DisclosureRow, RollingNumber, ChangeBadge, useChangeBurst } from './ui'

const minus = (n: number) => (n > 0 ? `−${formatMoney(n)}` : formatMoney(0))

/** Common parts of a return the estimate doesn't count (matches LeftOutCard in the iPhone app) */
const leftOut = (california: boolean) => [
  { label: 'Itemized deductions', detail: 'Mortgage interest and state and local taxes. If you itemize, you may owe less.' },
  { label: 'Child care', detail: 'The dependent care FSA and the child and dependent care credit.' },
  {
    label: 'Credits for lower incomes',
    detail: `The Earned Income Credit and the Saver's Credit${california ? ', plus CalEITC and the Young Child Tax Credit' : ''}.`,
  },
  { label: 'Investment and self-employment income', detail: 'Interest, dividends, capital gains, and freelance or business income.' },
]
const hasSavings = (s: { taxSavings: number } | null) => (s?.taxSavings ?? 0) > 0

interface ResultsSectionProps {
  calculator: ReturnType<typeof useTaxCalculator>
}

type Calc = ReturnType<typeof useTaxCalculator>

function IraGroup({
  title,
  who,
  deduction,
  rec,
  nonDeductible,
  contribution,
  year,
}: {
  year: TaxYear
  title: string
  who: 'you' | 'your spouse'
  deduction: NonNullable<NonNullable<Calc['results']>['spouseIraDeductionInfo']>
  rec: NonNullable<Calc['iraRecommendations']>
  nonDeductible: boolean
  contribution: number
}) {
  // The deduction only means something once there's an amount; "$0, fully deductible"
  // before anything is entered reads as a contradiction (matches the iPhone app)
  const showDeduction = contribution > 0
  // No pay from work to contribute from (pensions and Social Security don't count)
  const noCompensation = rec.globalLimit <= 0
  const eligibility = noCompensation
    ? 'No IRA room without earned income'
    : deduction.isNonDeductible
      ? "A Traditional IRA isn't deductible at your income"
      : deduction.isPartiallyDeductible
        ? 'A Traditional IRA is partly deductible at your income'
        : `You can deduct up to ${formatMoney(deduction.maxContribution)} in a Traditional IRA`
  const status = nonDeductible
    ? { text: 'Marked non-deductible', tone: 'text-secondary' }
    : noCompensation
      ? { text: 'Needs earned income', tone: 'text-secondary' }
      : deduction.isFullyDeductible
        ? { text: 'Fully deductible', tone: 'text-positive' }
        : deduction.isPartiallyDeductible
          ? { text: 'Partly deductible at this income', tone: 'text-warning' }
          : { text: 'Not deductible at this income', tone: 'text-negative' }

  const showBackdoor = deduction.isNonDeductible && !rec.rothEligible && rec.globalLimit > 0
  // Once a contribution is marked non-deductible (a backdoor Roth), the deduction coaching no longer applies
  const steps = nonDeductible ? [] : iraCoaching(rec, year, rec.estimatedTaxSavings, who)
  const footer = steps.length > 0
    ? <span className="block space-y-1.5">{steps.map(t => <span key={t} className="block">{t}</span>)}</span>
    : undefined

  return (
    <Group title={title} footer={footer}>
      {showDeduction && (
        <ValueRow
          label="Deductible amount"
          detail={<span className={status.tone}>{status.text}</span>}
          value={formatMoney(nonDeductible ? 0 : deduction.deductibleAmount)}
          emphasis
        />
      )}
      {!showDeduction && who === 'you' && (
        <ValueRow
          label={eligibility}
          detail={noCompensation ? undefined : 'Enter a Traditional IRA amount to see your deduction.'}
          value={null}
          emphasis
        />
      )}
      {rec.recommendedTrad > 0 && (
        <ValueRow label="Suggested Traditional IRA" value={formatMoney(rec.recommendedTrad)} />
      )}
      {rec.recommendedRoth > 0 && (
        <ValueRow label="Suggested Roth IRA" value={formatMoney(rec.recommendedRoth)} />
      )}
      {showBackdoor && !showDeduction && rec.recommendedTrad <= 0 && (
        <ValueRow label="Direct Roth IRA" value="Not eligible" />
      )}
    </Group>
  )
}

/* Where taxable income sits in its bracket (adapted from the Tide Progress moment).
 * The fill eases to its new width as inputs change. Ink, not blue: it isn't tappable. */
function BracketMeter({ position: p }: { position: BracketPosition }) {
  const percent = p.upper === null ? 100 : Math.round(p.progress * 100)
  const summary = p.until === null
    ? `Top bracket, ${p.ratePercent}%. ${formatMoney(p.into)} of taxable income is in it.`
    : p.until < 1
      ? `Top of the ${p.ratePercent}% bracket. ${formatMoney(p.into)} of taxable income is in it.`
      : `${p.ratePercent}% bracket. ${formatMoney(p.into)} of taxable income is in it, ${formatMoney(p.until)} until the ${p.nextRatePercent}% bracket.`
  return (
    <div className="px-[17px] py-3">
      <div className="flex items-baseline justify-between gap-3">
        <p className="text-[17px] text-label">{p.ratePercent}% bracket</p>
        <p className="text-right text-[14px] tabular-nums text-secondary">
          {p.until === null ? 'Top bracket' : p.until < 1 ? `Top of the ${p.ratePercent}% bracket` : `${formatMoney(p.until)} until ${p.nextRatePercent}%`}
        </p>
      </div>
      <div
        role="meter"
        aria-label="Position in tax bracket"
        aria-valuemin={0}
        aria-valuemax={100}
        aria-valuenow={percent}
        aria-valuetext={summary}
        className="mt-2 h-1.5 overflow-hidden rounded-full bg-fill/20"
      >
        <div
          className="h-full rounded-full bg-label transition-[width] duration-500 ease-[cubic-bezier(0.2,0.8,0.2,1)]"
          style={{ width: `${percent}%` }}
        />
      </div>
      <p className="mt-1.5 text-[14px] leading-[1.43] tabular-nums text-secondary">
        {formatMoney(p.into)} of taxable income is taxed at {p.ratePercent}%
      </p>
    </div>
  )
}

export default function ResultsSection({ calculator }: ResultsSectionProps) {
  const { inputs, results, iraRecommendations, spouseIraRecommendations } = calculator
  const [showBrackets, setShowBrackets] = useState(false)
  const [showCaBrackets, setShowCaBrackets] = useState(false)
  // Hooks run before the empty-state return
  const { delta } = useChangeBurst(results && inputs.filingStatus ? results.takeHomePay : null)

  const bracketBreakdown = results && inputs.filingStatus
    ? calculateTaxBracketBreakdown(results.taxableIncome, inputs.filingStatus, inputs.year)
    : []

  if (!results || !inputs.filingStatus) {
    return (
      <div className="lg:sticky lg:top-8">
        <div className="rounded-ds-lg border border-separator bg-surface px-6 py-12 text-center">
          <p className="text-[17px] font-semibold text-label">Your estimate shows up here</p>
          <p className="mx-auto mt-1 max-w-xs text-[15px] text-secondary">
            Choose a filing status and enter your income to start.
          </p>
        </div>
      </div>
    )
  }

  const takeHome = results.takeHomePay
  const isRefund = results.netIncomeTax < 0
  const federalLabel = isRefund ? 'Federal refund' : 'Federal tax'
  const ca = results.stateTax
  const caBreakdown = ca ? californiaBracketBreakdown(inputs.year, inputs.filingStatus, ca.taxableIncome) : []
  // "22%" for whole rates, "9.3%" for California's decimal ones
  const rateLabel = (rate: number) => `${+(rate * 100).toFixed(1)}%`
  const hasAdditionalMedicare = results.medicareTax > results.payrollWages * 0.0145 + 0.005
  const benefits = results.socialSecurityBenefits
  const benefitShare = benefits > 0 ? results.taxableSocialSecurity / benefits : 0
  const benefitDetail = results.taxableSocialSecurity <= 0
    ? `None of ${formatMoney(benefits)} is taxed at this income`
    : `${Math.round(benefitShare * 100)}% of ${formatMoney(benefits)} in benefits${benefitShare >= 0.85 - 1e-9 ? ', the most that’s taxed' : ''}`
  const hasNonWageIncome = results.pensionIncome > 0 || benefits > 0
  const caFooter = ca && [
    isCaliforniaProvisional(inputs.year) && `Uses the latest published brackets until California releases ${inputs.year} figures.`,
    results.taxableSocialSecurity > 0 && `California doesn’t tax Social Security, so the ${formatMoney(results.taxableSocialSecurity)} taxed federally is left out.`,
  ].filter(Boolean).join(' ')
  const tips = [
    results.potentialSavings401k && hasSavings(results.potentialSavings401k) && {
      label: `Add ${formatMoney(results.potentialSavings401k.additional401k)} to your 401(k)`,
      value: results.potentialSavings401k.taxSavings,
    },
    results.potentialSavingsMax401k && hasSavings(results.potentialSavingsMax401k) && {
      label: `Max out your 401(k)`,
      detail: `${formatMoney(results.maxAdditional401k)} of room left under the ${formatMoney(results.retirementLimit)} limit`,
      value: results.potentialSavingsMax401k.taxSavings,
    },
    results.potentialSavingsIRA && hasSavings(results.potentialSavingsIRA) && !inputs.isNonDeductibleIRA && {
      label: `Add ${formatMoney(results.potentialSavingsIRA.additionalIRA)} to your IRA`,
      value: results.potentialSavingsIRA.taxSavings,
    },
  ].filter(Boolean) as { label: string; detail?: string; value: number }[]

  return (
    <div className="space-y-8 lg:sticky lg:top-8" data-results-section id="results">
      {/* Summary */}
      <section className="glow-rim p-6" data-lit={delta !== null ? '' : undefined}>
        <div className="flex flex-wrap items-center justify-between gap-2">
          <p className="glow-dim text-[17px]">Estimated take-home pay</p>
          <ChangeBadge delta={delta} onTile />
        </div>
        <RollingNumber
          value={takeHome}
          className="mt-1 block font-display text-[44px] font-medium tracking-[-0.02em] tabular-nums sm:text-[56px]"
        />
        <p className="glow-dim mt-2 text-[17px] tabular-nums">About {formatMoney(takeHome / 12)} a month</p>
        {/* Each tile is a column with its value at the bottom, so values line up when a label wraps */}
        <div className={`mt-6 grid border-t border-white/10 pt-4 ${ca ? 'grid-cols-3' : 'grid-cols-2'}`}>
          <div className="flex flex-col justify-between">
            <p className="glow-dim text-[14px]">{federalLabel}</p>
            <p className="mt-0.5 text-[21px] font-semibold tabular-nums">{formatMoney(Math.abs(results.netIncomeTax))}</p>
          </div>
          <div className={`flex flex-col justify-between border-l border-white/10 ${ca ? 'pl-3' : 'pl-4'}`}>
            <p className="glow-dim text-[14px]">Federal effective rate</p>
            <p className="mt-0.5 text-[21px] font-semibold tabular-nums">{formatPercentage(results.effectiveRate)}</p>
          </div>
          {ca && (
            <div className="flex flex-col justify-between border-l border-white/10 pl-3">
              <p className="glow-dim text-[14px]">California</p>
              <p className="mt-0.5 text-[21px] font-semibold tabular-nums">{formatMoney(results.stateIncomeTax)}</p>
            </div>
          )}
        </div>
        <p className="glow-dim mt-4 text-[14px] leading-[1.43]">After income tax, payroll tax{ca ? ', SDI' : ''} and what you set aside for retirement and health accounts.</p>
      </section>

      {/* Breakdown */}
      <Group title="How it adds up">
        {(results.grossIncome > 0 || !hasNonWageIncome) && <ValueRow label="Wages" value={formatMoney(results.grossIncome)} />}
        {results.pensionIncome > 0 && <ValueRow label="Pensions and IRA withdrawals" value={formatMoney(results.pensionIncome)} />}
        {benefits > 0 && (
          <ValueRow label="Social Security, taxable part" detail={benefitDetail} value={formatMoney(results.taxableSocialSecurity)} />
        )}
        <ValueRow
          label="Pre-tax deductions"
          detail={results.rothCatchUpContributions > 0
            ? `Not the ${formatMoney(results.rothCatchUpContributions)} Roth catch-up, which is taxed now`
            : undefined}
          value={minus(results.totalDeductions)}
        />
        <ValueRow label="Standard deduction" value={minus(results.standardDeduction)} />
        {results.seniorDeduction > 0 && (
          <ValueRow label="Senior deduction" value={minus(results.seniorDeduction)} />
        )}
        {results.tipsDeduction > 0 && <ValueRow label="No tax on tips" value={minus(results.tipsDeduction)} />}
        {results.overtimeDeduction > 0 && <ValueRow label="No tax on overtime" value={minus(results.overtimeDeduction)} />}
        {results.carLoanInterestDeduction > 0 && <ValueRow label="Car loan interest" value={minus(results.carLoanInterestDeduction)} />}
        {results.charitableDeduction > 0 && <ValueRow label="Cash to charity" value={minus(results.charitableDeduction)} />}
        <ValueRow label="Taxable income" value={formatMoney(results.taxableIncome)} emphasis />
        <BracketMeter position={bracketPosition(results.taxableIncome, inputs.filingStatus, inputs.year)} />
        <ValueRow label="Tax before credits" value={formatMoney(results.taxBeforeCredits)} />
        {results.dependentCredit > 0 && (
          <ValueRow label="Child and dependent credits" value={minus(results.dependentCredit)} tone="positive" />
        )}
        {results.refundableChildCredit > 0 && (
          <ValueRow label="Refundable child credit" value={minus(results.refundableChildCredit)} tone="positive" />
        )}
        <ValueRow
          label={isRefund ? 'Federal refund' : 'Federal income tax'}
          value={formatMoney(Math.abs(results.netIncomeTax))}
          emphasis
          tone={isRefund ? 'positive' : undefined}
        />
        {bracketBreakdown.length > 0 && (
          <DisclosureRow label="Tax by bracket" open={showBrackets} onToggle={() => setShowBrackets(v => !v)} />
        )}
        {showBrackets && bracketBreakdown.map(b => (
          <ValueRow
            key={b.ratePercent}
            label={<span className={b.isActive ? 'font-semibold text-accent' : ''}>{b.ratePercent}%</span>}
            detail={`${formatMoney(b.incomeInBracket)} taxed · ${formatMoney(b.min)}–${b.max === 999999999 ? 'up' : formatMoney(b.max)}`}
            value={formatMoney(b.taxInBracket)}
          />
        ))}
      </Group>

      <Group
        title="Payroll taxes"
        footer={hasNonWageIncome ? 'Only wages owe payroll tax. Pensions and Social Security don’t.' : undefined}
      >
        <ValueRow label="Social Security" detail="6.2% up to the yearly wage cap" value={formatMoney(results.socialSecurityTax)} />
        <ValueRow label="Medicare" detail={hasAdditionalMedicare ? '1.45% + 0.9% on high wages' : '1.45%'} value={formatMoney(results.medicareTax)} />
        <ValueRow label="Total payroll tax" value={formatMoney(results.payrollTax)} emphasis />
      </Group>

      {ca && (
        <Group title="California" footer={caFooter || undefined}>
          <ValueRow label="California taxable income" value={formatMoney(ca.taxableIncome)} />
          <ValueRow label="Tax before credits" detail={`Top bracket ${formatPercentage(ca.marginalRate)}`} value={formatMoney(ca.taxBeforeCredits)} />
          {ca.exemptionCredits > 0 && <ValueRow label="Exemption credits" value={minus(ca.exemptionCredits)} tone="positive" />}
          {ca.rentersCredit > 0 && <ValueRow label="Renter's credit" value={minus(ca.rentersCredit)} tone="positive" />}
          {ca.surtax > 0 && <ValueRow label="Behavioral health tax" detail="1% over $1 million" value={formatMoney(ca.surtax)} />}
          <ValueRow label="California income tax" value={formatMoney(results.stateIncomeTax)} emphasis />
          <ValueRow
            label="State disability insurance"
            detail={results.payrollWages > 0
              ? `SDI, ${formatPercentage(CALIFORNIA_DATA[inputs.year].sdiRate * 100)} of wages`
              : 'SDI is only on wages'}
            value={formatMoney(results.statePayrollTax)}
          />
          {caBreakdown.length > 0 && (
            <DisclosureRow label="Tax by bracket" open={showCaBrackets} onToggle={() => setShowCaBrackets(v => !v)} />
          )}
          {showCaBrackets && caBreakdown.map(b => (
            <ValueRow
              key={b.rate}
              label={<span className={b.isActive ? 'font-semibold text-accent' : ''}>{rateLabel(b.rate)}</span>}
              detail={`${formatMoney(b.incomeInBracket)} taxed · ${formatMoney(b.min)}–${b.max === 999999999 ? 'up' : formatMoney(b.max)}`}
              value={formatMoney(b.taxInBracket)}
            />
          ))}
        </Group>
      )}

      {iraRecommendations && (
        <IraGroup
          title="Traditional IRA"
          who="you"
          deduction={results.iraDeductionInfo}
          rec={iraRecommendations}
          nonDeductible={inputs.isNonDeductibleIRA}
          contribution={inputs.iraContributions}
          year={inputs.year}
        />
      )}

      {inputs.filingStatus === 'marriedJointly' && spouseIraRecommendations && results.spouseIraDeductionInfo && (
        <IraGroup
          title="Spouse IRA"
          who="your spouse"
          deduction={results.spouseIraDeductionInfo}
          rec={spouseIraRecommendations}
          nonDeductible={inputs.isSpouseNonDeductibleIRA}
          contribution={inputs.spouseIraContributions}
          year={inputs.year}
        />
      )}

      {tips.length > 0 && (
        <Group title="Ways to lower your tax" footer="Savings are estimates at your current tax bracket.">
          {tips.map(t => (
            <ValueRow key={t.label} label={t.label} detail={t.detail} value={`Save ${formatMoney(t.value)}`} tone="positive" />
          ))}
        </Group>
      )}

      {/* Results read like advice, so say plainly what they are and what they don't count */}
      <Group
        title="What it leaves out"
        footer={`These are estimates based on published IRS${ca ? ' and FTB' : ''} figures, not tax or financial advice. Your actual tax and IRA limits depend on your full return, so check with a tax professional before acting on them.`}
      >
        {leftOut(Boolean(ca)).map(item => (
          <ValueRow key={item.label} label={item.label} detail={item.detail} value={null} />
        ))}
      </Group>
    </div>
  )
}
