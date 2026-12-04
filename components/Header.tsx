interface HeaderProps {
  year: number
}

export default function Header({ year }: HeaderProps) {
  return (
    <header className="mx-auto mb-8 max-w-5xl px-[17px] md:mb-12">
      <h1 className="font-display text-[34px] font-semibold leading-[1.1] tracking-[-0.011em] text-label md:text-[40px] md:tracking-normal">Tax Forecaster</h1>
      <p className="mt-1 text-[17px] text-secondary">Federal and California estimate using {year} IRS and FTB figures</p>
    </header>
  )
}
