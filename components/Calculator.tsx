'use client'

import { useEffect, useState } from 'react'
import Header from './Header'
import InputSection from './InputSection'
import ResultsSection from './ResultsSection'
import { useTaxCalculator } from '@/hooks/useTaxCalculator'
import { formatMoney } from '@/lib/utils'

export default function Calculator() {
  const calculator = useTaxCalculator()
  const { results, inputs } = calculator
  const [summaryInView, setSummaryInView] = useState(false)

  // Hide the phone summary bar while the full results are on screen.
  useEffect(() => {
    const el = document.getElementById('results')
    if (!el) return
    const observer = new IntersectionObserver(([entry]) => setSummaryInView(entry.isIntersecting))
    observer.observe(el)
    return () => observer.disconnect()
  }, [results !== null && inputs.filingStatus !== ''])

  const takeHome = results ? results.takeHomePay : 0
  const isRefund = (results?.netIncomeTax ?? 0) < 0
  const showBar = results && inputs.filingStatus && !summaryInView

  return (
    <>
      <Header year={inputs.year} />
      <div className="mx-auto grid max-w-5xl grid-cols-1 gap-8 lg:grid-cols-12">
        <div className="lg:col-span-7">
          <InputSection calculator={calculator} />
        </div>
        <div className="lg:col-span-5">
          <ResultsSection calculator={calculator} />
        </div>
      </div>

      {showBar && (
        <button
          type="button"
          onClick={() => document.getElementById('results')?.scrollIntoView({ behavior: 'smooth', block: 'start' })}
          className="fixed inset-x-0 bottom-0 z-40 flex items-center justify-between border-t border-separator bg-bg/80 px-8 pb-[calc(env(safe-area-inset-bottom)+12px)] pt-3 text-left backdrop-blur-[20px] backdrop-saturate-[1.8] lg:hidden"
          aria-label={`Take-home pay ${formatMoney(takeHome)}. Show full results`}
        >
          <span>
            <span className="block text-[14px] text-secondary">Take-home pay</span>
            <span className="block font-display text-[21px] font-semibold tabular-nums text-label">{formatMoney(takeHome)}</span>
          </span>
          <span className="text-right">
            <span className="block text-[14px] text-secondary">{isRefund ? 'Federal refund' : 'Federal tax'}</span>
            <span className={`block text-[17px] font-semibold tabular-nums ${isRefund ? 'text-positive' : 'text-label'}`}>{formatMoney(Math.abs(results.netIncomeTax))}</span>
          </span>
        </button>
      )}
    </>
  )
}
