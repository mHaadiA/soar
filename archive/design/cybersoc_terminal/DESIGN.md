---
name: CyberSOC Terminal
colors:
  surface: '#101419'
  surface-dim: '#101419'
  surface-bright: '#36393f'
  surface-container-lowest: '#0b0e14'
  surface-container-low: '#181c21'
  surface-container: '#1c2025'
  surface-container-high: '#272a30'
  surface-container-highest: '#32353b'
  on-surface: '#e0e2ea'
  on-surface-variant: '#c0c7d4'
  inverse-surface: '#e0e2ea'
  inverse-on-surface: '#2d3136'
  outline: '#8b919d'
  outline-variant: '#414752'
  surface-tint: '#a2c9ff'
  primary: '#a2c9ff'
  on-primary: '#00315c'
  primary-container: '#58a6ff'
  on-primary-container: '#003a6b'
  inverse-primary: '#0060aa'
  secondary: '#c1c7d0'
  on-secondary: '#2b3138'
  secondary-container: '#41474f'
  on-secondary-container: '#b0b5be'
  tertiary: '#ffba42'
  on-tertiary: '#432c00'
  tertiary-container: '#da9600'
  on-tertiary-container: '#4f3400'
  error: '#ffb4ab'
  on-error: '#690005'
  error-container: '#93000a'
  on-error-container: '#ffdad6'
  primary-fixed: '#d3e4ff'
  primary-fixed-dim: '#a2c9ff'
  on-primary-fixed: '#001c38'
  on-primary-fixed-variant: '#004882'
  secondary-fixed: '#dde3ec'
  secondary-fixed-dim: '#c1c7d0'
  on-secondary-fixed: '#161c23'
  on-secondary-fixed-variant: '#41474f'
  tertiary-fixed: '#ffddaf'
  tertiary-fixed-dim: '#ffba42'
  on-tertiary-fixed: '#281800'
  on-tertiary-fixed-variant: '#614000'
  background: '#101419'
  on-background: '#e0e2ea'
  surface-variant: '#32353b'
typography:
  display-lg:
    fontFamily: Inter
    fontSize: 32px
    fontWeight: '600'
    lineHeight: 40px
    letterSpacing: -0.02em
  headline-md:
    fontFamily: Inter
    fontSize: 24px
    fontWeight: '600'
    lineHeight: 32px
    letterSpacing: -0.01em
  headline-sm:
    fontFamily: Inter
    fontSize: 18px
    fontWeight: '600'
    lineHeight: 24px
  body-lg:
    fontFamily: Inter
    fontSize: 16px
    fontWeight: '400'
    lineHeight: 24px
  body-md:
    fontFamily: Inter
    fontSize: 14px
    fontWeight: '400'
    lineHeight: 20px
  body-sm:
    fontFamily: Inter
    fontSize: 12px
    fontWeight: '400'
    lineHeight: 18px
  code-md:
    fontFamily: JetBrains Mono
    fontSize: 13px
    fontWeight: '400'
    lineHeight: 20px
  label-bold:
    fontFamily: Inter
    fontSize: 12px
    fontWeight: '600'
    lineHeight: 16px
    letterSpacing: 0.05em
rounded:
  sm: 0.25rem
  DEFAULT: 0.5rem
  md: 0.75rem
  lg: 1rem
  xl: 1.5rem
  full: 9999px
spacing:
  base: 4px
  xs: 4px
  sm: 8px
  md: 16px
  lg: 24px
  xl: 40px
  gutter: 16px
  margin-mobile: 16px
  margin-desktop: 24px
---

## Brand & Style
The design system is engineered for the high-stakes environment of a Managed Security Service Provider (MSSP). The brand personality is **Professional, Calm, and Precise**. It avoids the "hacker" tropes of neon glows and matrix-style visuals in favor of a **Corporate Modern** aesthetic that prioritizes clarity, data density, and long-term visual comfort for SOC analysts.

The visual language communicates authority and reliability through:
- **Minimalism:** Use of whitespace as a structural tool to separate complex data sets.
- **Precision:** Thin, consistent borders and meticulous alignment.
- **Utility:** Every visual element serves a functional purpose; decorative elements are minimized to reduce cognitive load during incident response.

## Colors
This design system utilizes a sophisticated dark-mode palette designed for low eye strain. 

- **Foundations:** The primary canvas is a deep obsidian (#0B0E14). Interactive surfaces and panels use a slightly lifted slate (#161B22) to create natural depth without relying on heavy shadows.
- **Accents:** A controlled professional blue (#58A6FF) is the sole primary action color.
- **Semantics:** Status colors are high-chroma but used sparingly (chips, icons, thin indicators) to ensure "alert fatigue" is minimized.
- **Borders:** Muted blue-gray (#30363D) is used for all structural containment, providing a crisp definition between UI regions.

## Typography
The typography system prioritizes legibility in data-heavy environments. **Inter** is the primary typeface for its neutral, systematic rhythm and excellent readability at small sizes.

- **Scale:** Small increments between body sizes (12px, 14px, 16px) allow for high data density.
- **Technical Data:** **JetBrains Mono** is introduced for IP addresses, hash values, and logs to ensure character distinction (e.g., 0 vs O, 1 vs l).
- **Hierarchy:** Bold weights are used strictly for headers and primary labels. Upper-case transformation is reserved for small utility labels to create a clear "meta" layer of information.

## Layout & Spacing
The layout follows a **Fluid Grid** model optimized for wide-screen security consoles. 

- **Grid:** A 12-column grid is used for dashboard layouts. For the core workspace, a **Split-View** pattern is preferred, featuring a fixed-width navigation sidebar (240px), a fluid main content area, and a collapsible detail drawer (400px-600px).
- **Density:** A tight 4px base unit allows for "Compact" and "Comfortable" density modes. Tables and lists should utilize the 4px/8px increments to maximize the number of visible records.
- **Breakpoints:**
  - Mobile (<768px): Single column, hidden sidebar (hamburger menu), full-screen drawers.
  - Tablet (768px - 1280px): Collapsed sidebar (icons only), main content area.
  - Desktop (>1280px): Full expanded sidebar, multi-pane split views.

## Elevation & Depth
This design system uses **Tonal Layers** and **Thin Borders** instead of traditional shadows to define hierarchy.

- **Level 0 (Background):** #0B0E14 - The lowest layer.
- **Level 1 (Panels/Cards):** #161B22 - Surfaces for content, defined by a 1px border of #30363D.
- **Level 2 (Modals/Popovers):** #1D222A - Floating elements. These receive a subtle, 15% opacity black shadow with a 12px blur to provide separation from Level 1.
- **Focus States:** High-priority interactive elements use a 2px outer stroke of the Primary Blue (#58A6FF) with a 4px offset.

## Shapes
Shapes are **Rounded but Restrained**. A standard 8px (0.5rem) radius is applied to most containers to soften the technical interface while maintaining a professional, structured feel.

- **Small Components:** Buttons, input fields, and chips use a 6px radius.
- **Large Components:** Main content panels and modals use an 8px radius.
- **Selection Indicators:** Active states in sidebars use a 4px radius vertical bar on the leading edge.

## Components
- **Compact Data Tables:** Row heights fixed at 36px. Borders only between rows (none between columns). Use monochromatic icons for actions until hover.
- **Status Chips:** Subtle background tints (15% opacity of the status color) with high-contrast text and a 2px leading dot for color-blind accessibility.
- **Buttons:** 
  - Primary: Solid #58A6FF with dark text. 
  - Secondary: Ghost style with #30363D border and white text.
- **Input Fields:** Dark background (#0B0E14) with a #30363D border. Border changes to Primary Blue on focus.
- **Drawer/Sidebar:** Left-aligned navigation uses a dark-on-dark approach with subtle high-contrast active states. The right-side detail drawer slides over content to allow for deep-dive investigation without losing context.
- **Workspaces:** Utilize a "pane" system where users can toggle between a list view and a split view (70/30) for viewing alert details alongside the main table.