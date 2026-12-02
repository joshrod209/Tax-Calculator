interface HeaderProps {
  year: number
}

export default function Header({ year }: HeaderProps) {
  return (
    <header className="mx-auto mb-6 max-w-5xl px-4 md:mb-8">
      <h1 className="text-[34px] font-bold leading-tight tracking-tight text-label">Tax Forecaster</h1>
      <p className="text-[15px] text-secondary">Federal and California estimate using {year} IRS and FTB figures</p>
    </header>
  )
}
