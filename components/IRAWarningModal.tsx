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
        className="w-full max-w-[320px] overflow-hidden rounded-2xl bg-surface text-center shadow-2xl"
      >
        <div className="px-5 pb-4 pt-5">
          <h2 id="ira-alert-title" className="text-[17px] font-semibold text-label">IRA Not Deductible</h2>
          <div id="ira-alert-body" className="mt-1.5 space-y-2 text-[13px] leading-snug text-label">
            <p>
              At {formatMoney(magi)} of income (MAGI), {whose.toLowerCase()} Traditional IRA contributions won&apos;t lower the tax bill.
            </p>
            <p className="text-secondary">
              {rothEligible
                ? 'A Roth IRA may be a better fit.'
                : 'You can still contribute after tax and convert to a Roth (a backdoor Roth).'}
            </p>
          </div>
        </div>
        <div className="border-t border-separator">
          <button
            ref={primaryRef}
            onClick={onClose}
            className="h-11 w-full text-[17px] font-semibold text-accent hover:bg-fill/10"
          >
            Keep as Non-Deductible
          </button>
          <button
            onClick={onClearInput}
            className="h-11 w-full border-t border-separator text-[17px] text-accent hover:bg-fill/10"
          >
            Clear Amount
          </button>
        </div>
      </div>
    </div>
  )
}
