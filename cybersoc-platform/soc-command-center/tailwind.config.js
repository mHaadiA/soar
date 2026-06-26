module.exports = {
  content: ['./index.html', './src/**/*.{js,ts,jsx,tsx}'],
  theme: {
    extend: {
      colors: {
        border: 'rgba(148, 163, 184, 0.17)',
        bg: '#070b16',
        bg2: '#0b1224',
        panel: '#111a2e',
        panel2: '#152039',
        panel3: '#1b2844',
        text: '#eef5ff',
        muted: '#94a3b8',
        cyan: '#22d3ee',
        blue: '#3b82f6',
        green: '#22c55e',
        amber: '#f59e0b',
        orange: '#f97316',
        red: '#ef4444',
        purple: '#a855f7'
      },
      fontFamily: {
        sans: ['Inter', 'Segoe UI', 'Roboto', 'Arial', 'sans-serif']
      },
      boxShadow: {
        glow: '0 0 35px rgba(34, 211, 238, 0.28)',
        deep: '0 24px 80px rgba(0, 0, 0, 0.38)'
      }
    }
  },
  plugins: []
}
