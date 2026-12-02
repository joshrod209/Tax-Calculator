'use client'

import { useId, useState } from 'react'
import { ChevronDown, ChevronRight, Info, Minus, Plus } from 'lucide-react'

/* Inset grouped list section: small header above, rounded group, optional footer below. */
export function Group({
  title,
  footer,
  children,
}: {
  title?: React.ReactNode
  footer?: React.ReactNode
  children: React.ReactNode
}) {
  return (
    <section className="space-y-1.5">
      {title && (
        <h2 className="px-[17px] text-[14px] font-semibold tracking-[-0.016em] text-secondary">{title}</h2>
      )}
      <div className="ios-list overflow-hidden rounded-ds-lg border border-separator bg-surface">{children}</div>
      {footer && <div className="px-[17px] text-[14px] leading-[1.43] tracking-[-0.016em] text-secondary">{footer}</div>}
    </section>
  )
}

/* Label column used by every row: title, optional detail line and optional info button. */
function RowLabel({
  label,
  detail,
  help,
  htmlFor,
}: {
  label: React.ReactNode
  detail?: React.ReactNode
  help?: string
  htmlFor?: string
}) {
  const [showHelp, setShowHelp] = useState(false)
  const helpId = useId()
  return (
    <div className="min-w-0 flex-1">
      <div className="flex items-center gap-1">
        {htmlFor ? (
          <label htmlFor={htmlFor} className="text-[17px] leading-snug text-label">{label}</label>
        ) : (
          <span className="text-[17px] leading-snug text-label">{label}</span>
        )}
        {help && (
          <button
            type="button"
            onClick={() => setShowHelp(v => !v)}
            aria-expanded={showHelp}
            aria-controls={helpId}
            aria-label={`About ${typeof label === 'string' ? label : 'this field'}`}
            className="-my-2 flex h-8 w-8 shrink-0 items-center justify-center rounded-full text-accent hover:bg-fill/10"
          >
            <Info className="h-[17px] w-[17px]" />
          </button>
        )}
      </div>
      {detail && <p className="mt-0.5 text-[14px] leading-[1.43] tracking-[-0.016em] text-secondary">{detail}</p>}
      {help && showHelp && (
        <p id={helpId} className="mt-1 text-[14px] leading-[1.43] tracking-[-0.016em] text-secondary">{help}</p>
      )}
    </div>
  )
}

const rowClass = 'flex min-h-[44px] items-center gap-3 px-[17px] py-2.5'

/* Read-only label/value row. */
export function ValueRow({
  label,
  detail,
  value,
  emphasis = false,
  tone,
}: {
  label: React.ReactNode
  detail?: React.ReactNode
  value: React.ReactNode
  emphasis?: boolean
  tone?: 'positive' | 'accent'
}) {
  const toneClass = tone === 'positive' ? 'text-positive' : tone === 'accent' ? 'text-accent' : emphasis ? 'text-label' : 'text-secondary'
  return (
    <div className={rowClass}>
      <div className="min-w-0 flex-1">
        <p className={`text-[17px] leading-snug ${emphasis ? 'font-semibold text-label' : 'text-label'}`}>{label}</p>
        {detail && <p className="mt-0.5 text-[14px] leading-[1.43] tracking-[-0.016em] text-secondary">{detail}</p>}
      </div>
      <span className={`shrink-0 text-[17px] tabular-nums ${emphasis ? 'font-semibold' : ''} ${toneClass}`}>{value}</span>
    </div>
  )
}

/* Dollar amount entry row with the value right-aligned. */
export function MoneyRow({
  label,
  detail,
  help,
  value,
  onChange,
  max,
  onFocus,
}: {
  label: string
  detail?: React.ReactNode
  help?: string
  value: number
  onChange: (value: number) => void
  max?: number
  onFocus?: () => void
}) {
  const id = useId()
  return (
    <div className={rowClass}>
      <RowLabel label={label} detail={detail} help={help} htmlFor={id} />
      <div className="flex shrink-0 items-center rounded-ds-sm bg-fill/10 px-2.5 focus-within:ring-2 focus-within:ring-focus">
        <span className="text-[17px] text-tertiary" aria-hidden>$</span>
        <input
          id={id}
          type="number"
          inputMode="decimal"
          min={0}
          max={max}
          placeholder="0"
          value={value || ''}
          onFocus={onFocus}
          onChange={e => onChange(parseFloat(e.target.value) || 0)}
          className="h-9 w-28 bg-transparent pl-1 text-right text-[17px] tabular-nums text-label placeholder:text-tertiary focus:outline-none sm:w-32"
        />
      </div>
    </div>
  )
}

/* iOS-style switch. The real checkbox stays in the DOM for keyboard and screen readers. */
export function SwitchRow({
  label,
  detail,
  checked,
  onChange,
}: {
  label: React.ReactNode
  detail?: React.ReactNode
  checked: boolean
  onChange: (checked: boolean) => void
}) {
  return (
    <label className={`${rowClass} cursor-pointer`}>
      <div className="min-w-0 flex-1">
        <p className="text-[17px] leading-snug text-label">{label}</p>
        {detail && <p className="mt-0.5 text-[14px] leading-[1.43] tracking-[-0.016em] text-secondary">{detail}</p>}
      </div>
      <input
        type="checkbox"
        role="switch"
        checked={checked}
        onChange={e => onChange(e.target.checked)}
        className="peer sr-only"
      />
      <span
        aria-hidden
        className="relative h-[31px] w-[51px] shrink-0 rounded-full bg-fill/20 transition-colors duration-200 after:absolute after:left-[2px] after:top-[2px] after:h-[27px] after:w-[27px] after:rounded-full after:border after:border-black/10 after:bg-white after:transition-transform after:duration-200 peer-checked:bg-switch peer-checked:after:translate-x-[20px] peer-focus-visible:outline peer-focus-visible:outline-2 peer-focus-visible:outline-offset-2 peer-focus-visible:outline-focus"
      />
    </label>
  )
}

/* Whole-number stepper row (−  value  +). */
export function StepperRow({
  label,
  detail,
  value,
  onChange,
}: {
  label: string
  detail?: React.ReactNode
  value: number
  onChange: (value: number) => void
}) {
  const btn = 'press flex h-9 w-11 items-center justify-center text-accent disabled:text-tertiary hover:bg-fill/10'
  return (
    <div className={rowClass}>
      <RowLabel label={label} detail={detail} />
      <span className="w-6 text-right text-[17px] tabular-nums text-label" aria-live="polite">{value}</span>
      <div className="flex shrink-0 items-center overflow-hidden rounded-full bg-fill/10" role="group" aria-label={label}>
        <button type="button" className={btn} onClick={() => onChange(Math.max(0, value - 1))} disabled={value <= 0} aria-label={`Fewer ${label.toLowerCase()}`}>
          <Minus className="h-4 w-4" />
        </button>
        <span className="h-4 w-px bg-separator" aria-hidden />
        <button type="button" className={btn} onClick={() => onChange(value + 1)} aria-label={`More ${label.toLowerCase()}`}>
          <Plus className="h-4 w-4" />
        </button>
      </div>
    </div>
  )
}

/* Native select shown as a row with the value on the trailing side. */
export function SelectRow<T extends string>({
  label,
  value,
  onChange,
  options,
  placeholder,
}: {
  label: string
  value: T | ''
  onChange: (value: T) => void
  options: { value: T; label: string }[]
  placeholder?: string
}) {
  const id = useId()
  return (
    <div className={`${rowClass} relative`}>
      <label htmlFor={id} className="shrink-0 whitespace-nowrap text-[17px] leading-snug text-label">{label}</label>
      <div className="relative flex min-w-0 flex-1 items-center justify-end">
        <select
          id={id}
          value={value}
          onChange={e => onChange(e.target.value as T)}
          className={`h-9 max-w-full truncate appearance-none rounded-lg bg-transparent py-1 pl-2 pr-6 text-right text-[17px] focus:outline-none focus-visible:ring-2 focus-visible:ring-focus text-accent`}
        >
          {placeholder && <option value="" disabled>{placeholder}</option>}
          {options.map(o => (
            <option key={o.value} value={o.value}>{o.label}</option>
          ))}
        </select>
        <ChevronDown className="pointer-events-none absolute right-0 h-4 w-4 text-tertiary" aria-hidden />
      </div>
    </div>
  )
}

/* Row that opens and closes the rows after it. */
export function DisclosureRow({
  label,
  detail,
  open,
  onToggle,
}: {
  label: string
  detail?: React.ReactNode
  open: boolean
  onToggle: () => void
}) {
  return (
    <button type="button" onClick={onToggle} aria-expanded={open} className={`${rowClass} w-full text-left hover:bg-fill/5`}>
      <span className="flex-1 text-[17px] text-label">{label}</span>
      {detail && <span className="text-[17px] text-secondary tabular-nums">{detail}</span>}
      <ChevronRight className={`h-4 w-4 shrink-0 text-tertiary transition-transform duration-200 ${open ? 'rotate-90' : ''}`} aria-hidden />
    </button>
  )
}

/* Segmented control. */
export function Segmented<T extends string | number>({
  options,
  value,
  onChange,
  ariaLabel,
}: {
  options: { value: T; label: string }[]
  value: T
  onChange: (value: T) => void
  ariaLabel: string
}) {
  return (
    <div role="radiogroup" aria-label={ariaLabel} className="flex rounded-full bg-fill/[0.12] p-[3px]">
      {options.map(o => {
        const selected = o.value === value
        return (
          <button
            key={String(o.value)}
            type="button"
            role="radio"
            aria-checked={selected}
            onClick={() => onChange(o.value)}
            className={`press h-9 flex-1 rounded-full text-[15px] tabular-nums transition-colors ${
              selected ? 'border border-separator bg-segment font-semibold text-label' : 'border border-transparent text-label hover:bg-fill/10'
            }`}
          >
            {o.label}
          </button>
        )
      })}
    </div>
  )
}
