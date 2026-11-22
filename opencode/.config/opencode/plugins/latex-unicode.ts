import type { Plugin } from "@opencode-ai/plugin"
import { tool } from "@opencode-ai/plugin"

// Minimal LaTeX -> Unicode converter for terminal readability
// Similar to PR #45339 Unicode-only renderer, but as a plugin workaround
// until native TUI support lands. Handles fenced ```latex / ```math / ```tex blocks
// and inline $...$ via tool.

function latexToUnicode(src: string): string {
  let s = src

  // Common greek
  const greek: Record<string, string> = {
    "\\alpha": "α", "\\beta": "β", "\\gamma": "γ", "\\delta": "δ", "\\epsilon": "ε",
    "\\varepsilon": "ε", "\\zeta": "ζ", "\\eta": "η", "\\theta": "θ", "\\vartheta": "ϑ",
    "\\iota": "ι", "\\kappa": "κ", "\\lambda": "λ", "\\mu": "μ", "\\nu": "ν",
    "\\xi": "ξ", "\\pi": "π", "\\rho": "ρ", "\\sigma": "σ", "\\tau": "τ",
    "\\upsilon": "υ", "\\phi": "φ", "\\varphi": "ϕ", "\\chi": "χ", "\\psi": "ψ",
    "\\omega": "ω", "\\Gamma": "Γ", "\\Delta": "Δ", "\\Theta": "Θ", "\\Lambda": "Λ",
    "\\Xi": "Ξ", "\\Pi": "Π", "\\Sigma": "Σ", "\\Phi": "Φ", "\\Psi": "Ψ", "\\Omega": "Ω",
  }
  for (const [k, v] of Object.entries(greek)) {
    s = s.split(k).join(v)
  }

  // Operators
  s = s.replace(/\\sum\b/g, "Σ")
  s = s.replace(/\\prod\b/g, "∏")
  s = s.replace(/\\int\b/g, "∫")
  s = s.replace(/\\infty\b/g, "∞")
  s = s.replace(/\\cdot\b/g, "·")
  s = s.replace(/\\times\b/g, "×")
  s = s.replace(/\\pm\b/g, "±")
  s = s.replace(/\\approx\b/g, "≈")
  s = s.replace(/\\neq\b/g, "≠")
  s = s.replace(/\\leq\b/g, "≤")
  s = s.replace(/\\geq\b/g, "≥")
  s = s.replace(/\\to\b/g, "→")
  s = s.replace(/\\rightarrow\b/g, "→")
  s = s.replace(/\\left\b/g, "")
  s = s.replace(/\\right\b/g, "")
  s = s.replace(/\\mathrm\{([^}]*)\}/g, "$1")
  s = s.replace(/\\text\{([^}]*)\}/g, "$1")
  s = s.replace(/\\operatorname\{([^}]*)\}/g, "$1")
  s = s.replace(/\\operatorname\*?\{([^}]*)\}/g, "$1")
  s = s.replace(/\\Tr\b/g, "Tr")
  s = s.replace(/\\ell\b/g, "ℓ")
  s = s.replace(/\\hbar\b/g, "ℏ")

  // Fractions: \frac{a}{b} -> (a)/(b) or a/b
  s = s.replace(/\\frac\s*\{([^{}]*)\}\s*\{([^{}]*)\}/g, "($1)/($2)")
  // Nested frac fix: run twice
  s = s.replace(/\\frac\s*\{([^{}]*)\}\s*\{([^{}]*)\}/g, "($1)/($2)")

  // \sqrt and \boxed
  s = s.replace(/\\sqrt\s*\{([^{}]*)\}/g, "√($1)")
  s = s.replace(/\\sqrt\s*\[([^\]]*)\]\s*\{([^{}]*)\}/g, "√[$1]($2)")
  s = s.replace(/\\boxed\s*\{([^{}]*)\}/g, "[$1]")

  // Subscript/superscript: _{x} / ^{x}
  const supMap: Record<string, string> = { "0": "⁰", "1": "¹", "2": "²", "3": "³", "4": "⁴", "5": "⁵", "6": "⁶", "7": "⁷", "8": "⁸", "9": "⁹", "+": "⁺", "-": "⁻", "=": "⁼", "(": "⁽", ")": "⁾", "n": "ⁿ", "i": "ⁱ" }
  const subMap: Record<string, string> = { "0": "₀", "1": "₁", "2": "₂", "3": "₃", "4": "₄", "5": "₅", "6": "₆", "7": "₇", "8": "₈", "9": "₉", "+": "₊", "-": "₋", "=": "₌", "(": "₍", ")": "₎", "a": "ₐ", "e": "ₑ", "i": "ᵢ", "o": "ₒ", "u": "ᵤ", "n": "ₙ", "x": "ₓ" }
  s = s.replace(/\^\{([^{}]+)\}/g, (_, p) => {
    return [...p].map(c => supMap[c] ?? "^" + c).join("")
  })
  s = s.replace(/\^([A-Za-z0-9])/g, (_, p) => supMap[p] ?? "^" + p)
  s = s.replace(/_\{([^{}]+)\}/g, (_, p) => {
    return [...p].map(c => subMap[c] ?? "_" + c).join("")
  })
  s = s.replace(/_([A-Za-z0-9])/g, (_, p) => subMap[p] ?? "_" + p)

  // Clean up braces
  s = s.replace(/[{}]/g, "")
  // Collapse whitespace
  s = s.replace(/\s+/g, " ")

  // Handle \begin{aligned} etc: keep alignment at &
  s = s.replace(/\\begin\{[^}]+\}/g, "")
  s = s.replace(/\\end\{[^}]+\}/g, "")
  s = s.replace(/&/g, "  ")
  s = s.replace(/\\\\/g, "\n")

  return s.trim()
}

function extractFencedLatex(text: string): Array<{ raw: string, converted: string }> {
  const re = /```\s*(latex|math|tex)\s*\n([\s\S]*?)\n```/g
  const out: Array<{ raw: string, converted: string }> = []
  let m: RegExpExecArray | null
  while ((m = re.exec(text)) !== null) {
    const raw = m[2]
    out.push({ raw, converted: latexToUnicode(raw) })
  }
  return out
}

export const LatexUnicodePlugin: Plugin = async ({ client, directory }) => {
  await client.app.log({ body: { service: "latex-unicode", level: "info", message: "LatexUnicodePlugin loaded - render_maths tool available" } })
  return {
    tool: {
      render_maths: tool({
        description: "Render LaTeX math to Unicode for terminal display (like Lean pretty printer). Input is raw LaTeX without fences. Returns Unicode approximation. Use this when user asks to see math rendered.",
        args: {
          latex: tool.schema.string().describe("Raw LaTeX string, e.g. \\frac{a}{b} or S_{\\text{eff}} = ..."),
        },
        async execute(args) {
          const unicode = latexToUnicode(args.latex)
          return `LaTeX: ${args.latex}\nUnicode: ${unicode}`
        },
      }),
    },

    // Log fenced LaTeX blocks converted to Unicode for diagnostics.
    "experimental.session.compacting": async (input, output) => {
      // No-op, but ensures plugin loads
    },

    event: async ({ event }) => {
      // When a new assistant message arrives with fenced latex, log the Unicode version
      if (event.type === "message.updated") {
        const msg: any = (event as any).properties ?? (event as any).message ?? event
        const parts = msg?.parts ?? msg?.message?.parts ?? []
        for (const p of parts) {
          const text = p.text ?? p.content ?? ""
          if (typeof text === "string" && text.includes("```") && (text.includes("latex") || text.includes("math"))) {
            const blocks = extractFencedLatex(text)
            if (blocks.length > 0) {
              for (const b of blocks) {
                await client.app.log({
                  body: {
                    service: "latex-unicode",
                    level: "info",
                    message: `LaTeX fence rendered to Unicode: ${b.converted.slice(0, 200)}`,
                    extra: { raw: b.raw.slice(0, 500) },
                  },
                })
              }
            }
          }
        }
      }
    },
  }
}
