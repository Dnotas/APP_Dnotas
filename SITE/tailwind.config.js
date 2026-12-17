/** @type {import('tailwindcss').Config} */
export default {
  content: [
    "./index.html",
    "./src/**/*.{vue,js,ts,jsx,tsx}",
  ],
  theme: {
    extend: {
      fontFamily: {
        'inter': ['Inter', 'sans-serif'],
      },
      colors: {
        gray: {
          50: '#f9fafb',
          100: '#f3f4f6',
          200: '#e5e7eb',
          300: '#d1d5db',
          400: '#9ca3af',
          500: '#6b7280',
          600: '#4b5563',
          700: '#374151',
          800: '#1f2937',
          850: '#1a202c',
          900: '#111827',
          950: '#0f172a',
        },
        primary: {
          50: '#F4F3F1',
          100: '#EFEDEA',
          200: '#E3E0DC',
          300: '#D1CCC5',
          400: '#8A8580',
          500: '#1A1A1A',
          600: '#000000',
          700: '#000000',
          800: '#000000',
          900: '#000000',
        },
        success: { 50: '#F0FDF4', 500: '#16A34A', 600: '#15803D' },
        danger: { 50: '#FEF2F2', 500: '#DC2626', 600: '#B91C1C' },
        warning: { 50: '#FFFBEB', 500: '#D97706', 600: '#B45309' },
        dn: {
          bg: '#F4F3F1',
          surface: '#FCFBFA',
          surfaceRaised: '#EFEDEA',
          border: '#E3E0DC',
          textPrimary: '#000000',
          textSecondary: '#6B7280',
          action: '#000000',
          onAction: '#FFFFFF',
        },
      },
      borderRadius: { card: '12px', button: '8px', pill: '12px' },
      backgroundImage: {
        'gradient-radial': 'radial-gradient(var(--tw-gradient-stops))',
        'gradient-conic': 'conic-gradient(from 180deg at 50% 50%, var(--tw-gradient-stops))',
      },
      animation: {
        'pulse-slow': 'pulse 3s cubic-bezier(0.4, 0, 0.6, 1) infinite',
        'bounce-light': 'bounce 2s infinite',
        'fade-in': 'fadeIn 0.5s ease-in-out',
        'slide-up': 'slideUp 0.3s ease-out',
        'glow': 'glow 2s ease-in-out infinite alternate',
      },
      keyframes: {
        fadeIn: {
          '0%': { opacity: '0', transform: 'translateY(10px)' },
          '100%': { opacity: '1', transform: 'translateY(0)' },
        },
        slideUp: {
          '0%': { transform: 'translateY(100%)' },
          '100%': { transform: 'translateY(0)' },
        },
        glow: {
          '0%': { boxShadow: '0 0 5px rgba(59, 130, 246, 0.5)' },
          '100%': { boxShadow: '0 0 20px rgba(59, 130, 246, 0.8)' },
        },
      },
      backdropBlur: {
        xs: '2px',
      },
    },
  },
  plugins: [],
}