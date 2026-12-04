'use client'

import { useEffect, useId, useRef, useState } from 'react'
import { ChevronDown, ChevronRight, Info, Minus, Plus } from 'lucide-react'
import { formatMoney } from '@/lib/utils'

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

const prefersReducedMotion = () =>
  typeof window !== 'undefined' && window.matchMedia('(prefers-reduced-motion: reduce)').matches

export interface SliderStop {
  value: number
  label: string
}

/* Dollar amount entry row with the value right-aligned.
 * With `max`, an entry above the limit is capped there: the field shakes once and a
 * message says why, so the number never changes silently.
 * With `slider`, a contribution slider sits under the field in the same list row. */
export function MoneyRow({
  label,
  detail,
  help,
  value,
  onChange,
  max,
  capMessage,
  onFocus,
  slider,
}: {
  label: string
  detail?: React.ReactNode
  help?: string
  value: number
  onChange: (value: number) => void
  max?: number
  /** Shown when an entry is capped; defaults to "Capped at the $X limit" */
  capMessage?: string
  onFocus?: () => void
  slider?: { stops?: SliderStop[]; step?: number }
}) {
  const id = useId()
  const fieldRef = useRef<HTMLDivElement>(null)
  const [capped, setCapped] = useState(false)

  // The limit can drop (age toggles, filing status); clear the note once the value fits
  useEffect(() => {
    if (capped && (max === undefined || value < max)) setCapped(false)
  }, [value, max, capped])

  const handleChange = (raw: number) => {
    if (max !== undefined && raw > max) {
      onChange(max)
      setCapped(true)
      if (!prefersReducedMotion()) {
        fieldRef.current?.animate(
          [
            { transform: 'translateX(0)' },
            { transform: 'translateX(-5px)' },
            { transform: 'translateX(5px)' },
            { transform: 'translateX(-3px)' },
            { transform: 'translateX(3px)' },
            { transform: 'translateX(0)' },
          ],
          { duration: 320, easing: 'ease-out' }
        )
      }
      return
    }
    setCapped(false)
    onChange(raw)
  }

  return (
    <div>
      <div className={rowClass}>
        <RowLabel label={label} detail={detail} help={help} htmlFor={id} />
        <div ref={fieldRef} className="flex shrink-0 items-center rounded-ds-sm bg-fill/10 px-2.5 focus-within:ring-2 focus-within:ring-focus">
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
            onChange={e => handleChange(Math.max(0, parseFloat(e.target.value) || 0))}
            aria-describedby={capped ? `${id}-cap` : undefined}
            className="h-9 w-28 bg-transparent pl-1 text-right text-[17px] tabular-nums text-label placeholder:text-tertiary focus:outline-none sm:w-32"
          />
        </div>
      </div>
      <p id={`${id}-cap`} role="status" className={capped ? 'px-[17px] pb-2.5 -mt-1 text-right text-[14px] leading-[1.43] text-warning' : 'sr-only'}>
        {capped ? (capMessage ?? `Capped at the ${formatMoney(max ?? 0)} limit`) : ''}
      </p>
      {slider && max !== undefined && max > 0 && (
        <ContributionSlider
          label={label}
          value={value}
          max={max}
          step={slider.step ?? 100}
          stops={slider.stops ?? []}
          onChange={v => { setCapped(false); onChange(v) }}
        />
      )}
    </div>
  )
}

/* Drag to try amounts. Snaps to $0, the limit and any stop (e.g. the amount that
 * drops taxable income into a lower bracket), so those points are easy to land on. */
function ContributionSlider({
  label,
  value,
  max,
  step,
  stops,
  onChange,
}: {
  label: string
  value: number
  max: number
  step: number
  stops: SliderStop[]
  onChange: (value: number) => void
}) {
  const snapRange = max * 0.025
  const visibleStops = stops.filter(st => st.value > 0 && st.value < max)
  const pct = (v: number) => `${Math.min(100, Math.max(0, (v / max) * 100))}%`

  const handle = (raw: number) => {
    let v = raw
    for (const target of [0, max, ...visibleStops.map(st => st.value)]) {
      if (Math.abs(raw - target) <= snapRange) { v = target; break }
    }
    onChange(Math.round(v))
  }

  // Hide an end label when a stop's label would collide with it
  const nearStart = visibleStops.some(st => st.value / max < 0.18)
  const nearEnd = visibleStops.some(st => st.value / max > 0.82)

  return (
    <div className="px-[17px] pb-3">
      <div className="relative h-8">
        {/* track, fill and stop ticks are drawn under the transparent native range input */}
        <div className="absolute inset-x-[14px] top-1/2 h-1 -translate-y-1/2 rounded-full bg-fill/20">
          <div className="h-full rounded-full bg-accent transition-[width] duration-100" style={{ width: pct(value) }} />
          {visibleStops.map(st => (
            <span
              key={st.label}
              aria-hidden
              className="absolute top-1/2 h-3 w-0.5 -translate-x-1/2 -translate-y-1/2 rounded-full bg-label/60"
              style={{ left: pct(st.value) }}
            />
          ))}
        </div>
        <input
          type="range"
          min={0}
          max={max}
          step={step}
          value={Math.min(value, max)}
          onChange={e => handle(parseFloat(e.target.value))}
          aria-label={`${label} amount`}
          aria-valuetext={formatMoney(value)}
          className="range-input absolute inset-0 w-full"
        />
      </div>
      <div className="relative mx-[14px] h-4 text-[12px] leading-4 text-secondary" aria-hidden>
        {!nearStart && <span className="absolute left-0 -translate-x-1/2">$0</span>}
        {visibleStops.map(st => (
          <span key={st.label} className="absolute -translate-x-1/2 whitespace-nowrap font-semibold text-label" style={{ left: pct(st.value) }}>
            {st.label}
          </span>
        ))}
        {!nearEnd && <span className="absolute right-0 translate-x-1/2">Max</span>}
      </div>
    </div>
  )
}

/* Digits roll to their new value (from the Odometer Stepper moment). Screen readers
 * get the plain formatted value. */
export function RollingNumber({ value, className = '' }: { value: number; className?: string }) {
  const text = formatMoney(value)
  const chars = text.split('')
  return (
    <span className={className}>
      <span className="sr-only">{text}</span>
      <span aria-hidden className="inline-flex overflow-hidden leading-[1.1]">
        {chars.map((ch, i) => {
          const key = chars.length - i // keep columns stable from the right as the length changes
          if (!/\d/.test(ch)) return <span key={`s${key}`} className="inline-block h-[1.1em]">{ch}</span>
          const d = Number(ch)
          return (
            <span key={`d${key}`} className="inline-block h-[1.1em] overflow-hidden">
              <span
                className="flex flex-col transition-transform duration-500 ease-[cubic-bezier(0.2,0.8,0.2,1)]"
                style={{ transform: `translateY(-${d * 1.1}em)` }}
              >
                {[0, 1, 2, 3, 4, 5, 6, 7, 8, 9].map(n => <span key={n} className="h-[1.1em]">{n}</span>)}
              </span>
            </span>
          )
        })}
      </span>
    </span>
  )
}

/* Tracks a burst of edits: the change since the burst began, cleared ~2 s after the
 * last edit. `announcement` updates once per burst for a polite live region. */
export function useChangeBurst(value: number | null, settleMs = 2200) {
  const prev = useRef(value)
  const base = useRef<number | null>(null)
  const timer = useRef<ReturnType<typeof setTimeout>>()
  const [delta, setDelta] = useState<number | null>(null)
  const [settled, setSettled] = useState<{ delta: number; at: number } | null>(null)

  useEffect(() => {
    if (value === null || prev.current === null) { prev.current = value; return }
    if (value === prev.current) return
    if (base.current === null) base.current = prev.current
    prev.current = value
    const d = value - base.current
    setDelta(Math.abs(d) < 0.5 ? null : d)
    clearTimeout(timer.current)
    timer.current = setTimeout(() => {
      if (Math.abs(d) >= 0.5) setSettled({ delta: d, at: Date.now() })
      base.current = null
      setDelta(null)
    }, settleMs)
  }, [value, settleMs])

  useEffect(() => () => clearTimeout(timer.current), [])
  return { delta, settled }
}

/* "+$1,650" / "−$220" chip for the change in take-home pay. Arrow and sign carry the
 * meaning, not color alone. */
export function ChangeBadge({ delta, onTile = false }: { delta: number | null; onTile?: boolean }) {
  const shown = delta !== null
  const up = (delta ?? 0) > 0
  const tone = onTile
    ? up ? 'bg-white/10 glow-success' : 'bg-white/10 text-[#f4f4f7]'
    : up ? 'bg-positive/10 text-positive' : 'bg-fill/15 text-label'
  return (
    <span
      aria-hidden
      className={`inline-flex items-center rounded-full px-2 text-[14px] font-semibold tabular-nums leading-6 transition-opacity duration-200 ${tone} ${shown ? 'opacity-100' : 'opacity-0'}`}
    >
      {shown && <>{up ? '↑ +' : '↓ −'}{formatMoney(Math.abs(delta!))}</>}
    </span>
  )
}

/* iOS-style switch. The real checkbox stays in the DOM for keyboard and screen readers.
 * `disabled` locks it (e.g. on because another answer settles it); `detail` should say why. */
export function SwitchRow({
  label,
  detail,
  checked,
  onChange,
  disabled = false,
}: {
  label: React.ReactNode
  detail?: React.ReactNode
  checked: boolean
  onChange: (checked: boolean) => void
  disabled?: boolean
}) {
  return (
    <label className={`${rowClass} ${disabled ? 'cursor-default' : 'cursor-pointer'}`}>
      <div className="min-w-0 flex-1">
        <p className="text-[17px] leading-snug text-label">{label}</p>
        {detail && <p className="mt-0.5 text-[14px] leading-[1.43] tracking-[-0.016em] text-secondary">{detail}</p>}
      </div>
      <input
        type="checkbox"
        role="switch"
        checked={checked}
        disabled={disabled}
        onChange={e => onChange(e.target.checked)}
        className="peer sr-only"
      />
      <span
        aria-hidden
        className="relative h-[31px] w-[51px] shrink-0 rounded-full bg-fill/20 transition-colors duration-200 after:absolute after:left-[2px] after:top-[2px] after:h-[27px] after:w-[27px] after:rounded-full after:border after:border-black/10 after:bg-white after:transition-transform after:duration-200 peer-checked:bg-switch peer-checked:after:translate-x-[20px] peer-disabled:opacity-50 peer-focus-visible:outline peer-focus-visible:outline-2 peer-focus-visible:outline-offset-2 peer-focus-visible:outline-focus"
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
