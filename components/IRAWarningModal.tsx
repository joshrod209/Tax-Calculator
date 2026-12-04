'use client'

import { useEffect, useRef } from 'react'
import { formatMoney } from '@/lib/utils'

interface IRAWarningModalProps {
  isOpen: boolean
  onClose: () => void
  onClearInput: () => void
  isSpouse: boolean
  magi: number
  rothEligible: boolean
}

export default function IRAWarningModal({
  isOpen,
  onClose,
  onClearInput,
  isSpouse,
  magi,
  rothEligible
}: IRAWarningModalProps) {
  const primaryRef = useRef<HTMLButtonElement>(null)

  useEffect(() => {
    if (!isOpen) return
    primaryRef.current?.focus()
    const onKey = (e: KeyboardEvent) => { if (e.key === 'Escape') onClose() }
    window.addEventListener('keydown', onKey)
    return () => window.removeEventListener('keydown', onKey)
  }, [isOpen, onClose])

  if (!isOpen) return null

  const whose = isSpouse ? "Your spouse's" : 'Your'

  return (
    <div
      className="fixed inset-0 z-50 flex items-center justify-center bg-black/40 p-6"
      onClick={e => { if (e.target === e.currentTarget) onClose() }}
    >
      <div
        role="alertdialog"
        aria-modal="true"
        aria-labelledby="ira-alert-title"
        aria-describedby="ira-alert-body"
        className="w-full max-w-[360px] rounded-ds-lg border border-separator bg-surface p-6 text-center"
      >
        <h2 id="ira-alert-title" className="font-display text-[21px] font-semibold leading-[1.19] text-label">IRA Not Deductible</h2>
        <div id="ira-alert-body" className="mt-2 space-y-2 text-[17px] leading-[1.47] text-label">
          <p>
            At {formatMoney(magi)} of income (MAGI), {whose.toLowerCase()} Traditional IRA contributions won&apos;t lower the tax bill.
          </p>
          <p className="text-[14px] leading-[1.43] text-secondary">
            {rothEligible
              ? 'A Roth IRA may be a better fit.'
              : 'You can still contribute after tax and convert to a Roth (a backdoor Roth).'}
          </p>
        </div>
        <div className="mt-6 flex flex-col gap-3">
          <button
            ref={primaryRef}
            onClick={onClose}
            className="press h-11 w-full rounded-full bg-button px-[22px] text-[17px] text-white"
          >
            Keep as Non-Deductible
          </button>
          <button
            onClick={onClearInput}
            className="press h-11 w-full rounded-full border border-accent px-[22px] text-[17px] text-accent"
          >
            Clear Amount
          </button>
        </div>
      </div>
    </div>
  )
}
