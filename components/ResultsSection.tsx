'use client'

import { useState } from 'react'
import { useTaxCalculator } from '@/hooks/useTaxCalculator'
import { formatMoney, formatPercentage, calculateTaxBracketBreakdown } from '@/lib/utils'
import { Group, ValueRow, DisclosureRow } from './ui'

const minus = (n: number) => (n > 0 ? `−${formatMoney(n)}` : formatMoney(0))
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
  showDeduction,
}: {
  title: string
  who: 'you' | 'your spouse'
  deduction: NonNullable<NonNullable<Calc['results']>['spouseIraDeductionInfo']>
  rec: NonNullable<Calc['iraRecommendations']>
  nonDeductible: boolean
  showDeduction: boolean
}) {
  const status = nonDeductible
    ? { text: 'Marked non-deductible', tone: 'text-secondary' }
    : deduction.isFullyDeductible
      ? { text: 'Fully deductible', tone: 'text-positive' }
      : deduction.isPartiallyDeductible
        ? { text: 'Partly deductible at this income', tone: 'text-warning' }
        : { text: 'Not deductible at this income', tone: 'text-negative' }

  const showBackdoor = deduction.isNonDeductible && !rec.rothEligible && rec.globalLimit > 0
  const footer = showBackdoor
    ? <>A backdoor Roth may fit: contribute {formatMoney(rec.globalLimit)} to a non-deductible Traditional IRA, then convert it to a Roth. It works best when {who === 'you' ? 'you have' : 'your spouse has'} no other Traditional IRA balance (pro-rata rule).</>
    : rec.estimatedTaxSavings > 0 && !nonDeductible && rec.recommendedTrad > 0
      ? <>Putting {formatMoney(rec.recommendedTrad)} in a Traditional IRA lowers the tax bill by about {formatMoney(rec.estimatedTaxSavings)}.</>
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

export default function ResultsSection({ calculator }: ResultsSectionProps) {
  const { inputs, results, iraRecommendations, spouseIraRecommendations } = calculator
  const [showBrackets, setShowBrackets] = useState(false)

  const bracketBreakdown = results && inputs.filingStatus
    ? calculateTaxBracketBreakdown(results.taxableIncome, inputs.filingStatus, inputs.year)
    : []

  if (!results || !inputs.filingStatus) {
    return (
      <div className="lg:sticky lg:top-8">
        <div className="rounded-xl bg-surface px-6 py-10 text-center">
          <p className="text-[17px] font-semibold text-label">Your estimate shows up here</p>
          <p className="mx-auto mt-1 max-w-xs text-[15px] text-secondary">
            Choose a filing status and enter your income to start.
          </p>
        </div>
      </div>
    )
  }

  const takeHome = results.grossIncome - results.taxObligation - results.totalContributions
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
      <section className="rounded-xl bg-surface p-5" aria-live="polite">
        <p className="text-[15px] text-secondary">Estimated take-home pay</p>
        <p className="mt-1 text-[44px] font-bold leading-none tracking-tight tabular-nums text-label sm:text-5xl">
          {formatMoney(takeHome)}
        </p>
        <p className="mt-2 text-[15px] text-secondary tabular-nums">About {formatMoney(takeHome / 12)} a month</p>
        <div className="mt-5 grid grid-cols-2 border-t border-separator pt-4">
          <div>
            <p className="text-[13px] text-secondary">Federal tax</p>
            <p className="mt-0.5 text-[20px] font-semibold tabular-nums text-label">{formatMoney(results.taxObligation)}</p>
          </div>
          <div className="border-l border-separator pl-4">
            <p className="text-[13px] text-secondary">Effective rate</p>
            <p className="mt-0.5 text-[20px] font-semibold tabular-nums text-label">{formatPercentage(results.effectiveRate)}</p>
          </div>
        </div>
      </section>

      {/* Breakdown */}
      <Group title="How it adds up">
        <ValueRow label="Gross income" value={formatMoney(results.grossIncome)} />
        <ValueRow label="Pre-tax deductions" value={minus(results.totalDeductions)} />
        <ValueRow label="Standard deduction" value={minus(results.standardDeduction)} />
        {results.seniorDeduction > 0 && (
          <ValueRow label="Senior deduction" value={minus(results.seniorDeduction)} />
        )}
        <ValueRow label="Taxable income" value={formatMoney(results.taxableIncome)} emphasis />
        <ValueRow label="Tax before credits" detail={`Top bracket ${results.bracketInfo.rateName}`} value={formatMoney(results.taxBeforeCredits)} />
        {results.dependentCredit > 0 && (
          <ValueRow label="Child and dependent credits" value={minus(results.dependentCredit)} tone="positive" />
        )}
        <ValueRow label="Total tax" value={formatMoney(results.taxObligation)} emphasis />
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

      {iraRecommendations && (
        <IraGroup
          title="Traditional IRA"
          who="you"
          deduction={results.iraDeductionInfo}
          rec={iraRecommendations}
          nonDeductible={inputs.isNonDeductibleIRA}
          showDeduction
        />
      )}

      {inputs.filingStatus === 'marriedJointly' && spouseIraRecommendations && results.spouseIraDeductionInfo && (
        <IraGroup
          title="Spouse IRA"
          who="your spouse"
          deduction={results.spouseIraDeductionInfo}
          rec={spouseIraRecommendations}
          nonDeductible={inputs.isSpouseNonDeductibleIRA}
          showDeduction={inputs.spouseIraContributions > 0}
        />
      )}

      {tips.length > 0 && (
        <Group title="Ways to lower your tax" footer="Savings are estimates at your current tax bracket.">
          {tips.map(t => (
            <ValueRow key={t.label} label={t.label} detail={t.detail} value={`Save ${formatMoney(t.value)}`} tone="positive" />
          ))}
        </Group>
      )}
    </div>
  )
}
