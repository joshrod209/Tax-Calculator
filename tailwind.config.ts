import type { Config } from 'tailwindcss'

// Colors come from CSS variables in app/globals.css (tokens from DESIGN.md),
// so light and dark mode share one set of names.
const token = (name: string) => `rgb(var(--${name}) / <alpha-value>)`

const config: Config = {
  content: [
    './pages/**/*.{js,ts,jsx,tsx,mdx}',
    './components/**/*.{js,ts,jsx,tsx,mdx}',
    './app/**/*.{js,ts,jsx,tsx,mdx}',
  ],
  theme: {
    extend: {
      fontFamily: {
        // SF Pro on Apple devices; Inter (DESIGN.md's substitute) everywhere else
        sans: ['-apple-system', 'BlinkMacSystemFont', '"SF Pro Text"', 'var(--font-inter)', 'system-ui', 'sans-serif'],
        display: ['-apple-system', 'BlinkMacSystemFont', '"SF Pro Display"', 'var(--font-inter)', 'system-ui', 'sans-serif'],
      },
      borderRadius: {
        // DESIGN.md radius scale
        'ds-sm': '8px',
        'ds-md': '11px',
        'ds-lg': '18px',
      },
      colors: {
        bg: token('bg'),
        surface: token('surface'),
        fill: token('fill'),
        segment: token('segment'),
        label: token('label'),
        secondary: token('secondary'),
        tertiary: token('tertiary'),
        separator: token('separator'),
        accent: token('accent'),
        focus: token('focus'),
        switch: token('switch'),
        button: token('button'),
        positive: token('positive'),
        negative: token('negative'),
        warning: token('warning'),
        tile: token('tile'),
        'on-tile': token('on-tile'),
        'on-tile-muted': token('on-tile-muted'),
      },
    },
  },
  plugins: [],
}
export default config
