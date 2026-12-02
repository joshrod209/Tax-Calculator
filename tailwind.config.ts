import type { Config } from 'tailwindcss'

// Colors come from CSS variables in app/globals.css so light and dark mode share one set of names.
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
        sans: ['-apple-system', 'BlinkMacSystemFont', '"SF Pro Text"', '"Segoe UI"', 'Roboto', '"Helvetica Neue"', 'Arial', 'sans-serif'],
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
        switch: token('switch'),
        positive: token('positive'),
        negative: token('negative'),
        warning: token('warning'),
      },
    },
  },
  plugins: [],
}
export default config
