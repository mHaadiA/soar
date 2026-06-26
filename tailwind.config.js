/** @type {import('tailwindcss').Config} */
export default {
  content: [
    "./index.html",
    "./src/**/*.{js,ts,jsx,tsx}",
  ],
  theme: {
    extend: {
      colors: {
        'soc-base':           '#0b0e14',
        'soc-bg':             '#101419',
        'soc-surface':        '#181c21',
        'soc-container':      '#1c2025',
        'soc-container-high': '#272a30',
        'soc-border':         '#414752',
        'soc-border-light':   '#8b919d',
        'soc-text':           '#e0e2ea',
        'soc-text-dim':       '#c0c7d4',
        'soc-blue':           '#58a6ff',
        'soc-blue-light':     '#a2c9ff',
        'soc-amber':          '#ffba42',
        'soc-red':            '#ffb4ab',
        'soc-red-dark':       '#93000a',
      },
      fontFamily: {
        'soc-sans': ['Inter', 'system-ui', 'sans-serif'],
        'soc-mono': ['"JetBrains Mono"', 'monospace'],
      },
    },
  },
  plugins: [],
}
