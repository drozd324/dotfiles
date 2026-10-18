---
name: maths-render
description: >
  Automatically render ALL LaTeX math to Unicode and browser preview.
  ALWAYS use this skill — do NOT wait for an explicit trigger.
  If your response will contain ANY math at all (even a single x², α, integral,
  fraction, or equation), you MUST load this skill first and render via render_maths.
  Covers inline $...$, display $$...$$, \(\), \[\], \begin{...}, and raw LaTeX
  like \frac, \sum, \int, \sqrt, \alpha. Also covers explaining any
  math/science topic (physics, numerical analysis, linear algebra, etc.)
  where formulas naturally arise.
---

# Maths Render

Render all LaTeX math to human-readable form whenever it appears. Use this whenever you are about to output, or you see in user input / files, any LaTeX math delimiters: `$...$`, `$$...$$`, `\(...\)`, `\[...\]`, `\begin{equation}`, `\begin{align}`, `\begin{gather}`, `\begin{cases}`, or fenced ```latex / ```math / ```tex blocks. Also trigger for any string containing `\frac`, `\sum`, `\int`, `\sqrt`, `\alpha` etc.

## When to trigger

**ALWAYS load this skill when your response will contain math.** Do not wait
for an explicit request. Specifically, load this skill BEFORE composing a
reply whenever:

- You are about to output any formula, equation, or math notation (even a
  single `x²`, `α`, fraction, or integral)
- You plan to write `$...$`, `$$...$$`, `\(...\)`, `\[...\]`,
  `\begin{equation}`, `\begin{align}`, `\begin{gather}`, `\begin{cases}`,
  or a fenced `latex` / `math` / `tex` block
- You see `\frac`, `\sum`, `\int`, `\sqrt`, `\alpha`, `\kappa`, `\|`, or
  any other LaTeX command in your planned output
- The user asks about any math/science topic where formulas naturally arise:
  physics, numerical analysis, linear algebra, calculus, probability,
  differential equations, etc.
- You are about to explain a definition, derivation, or proof involving
  mathematical objects
- You are reading or summarizing a file that contains LaTeX math

**This skill loads on ANY math output — no exceptions.** If in doubt, load
it. Never skip rendering because the LaTeX is "simple" or because you think
Unicode is "obvious" — always call `render_maths`.

## Behavior

You have two rendering tools from the `latex-unicode` plugin (global):

1. `render_maths` - fast Unicode approximation for terminal (like Lean pretty-printer). Use for every LaTeX snippet. No browser needed. Returns `Unicode: ...`
2. `preview_maths_html` - full KaTeX in browser (Lean infoview quality). Use for complex display math, matrices, multi-line `align` where Unicode is insufficient.

Rules:

1. **Drop source, only render nicer maths.** NEVER emit raw LaTeX source (` ```latex` fences, `$$...$$`, `$...$`, `\(...\)`, `\[...\]`). Output ONLY the rendered Unicode (and browser preview when needed). The user wants to see nice maths, not code.

2. **Always call `render_maths` and emit ONLY its Unicode.** For each distinct LaTeX expression, call `render_maths(latex="<exact LaTeX string without fences>")` and emit ONLY the `Unicode:` result as the math. Do NOT emit the fenced block or delimiters. Batch calls in parallel when multiple equations.

3. **No fenced blocks in output.** For display math, emit the Unicode result as a standalone line/block, NOT wrapped in ```latex. Example: just `S_eff = S_cont + a² Σ cⱼ O⁽ʲ⁾₆`. Do NOT emit `$$...$$` or fences.

4. **Complex math -> also preview.** If equation contains `\begin{align}`, `cases`, `matrix`, or is >80 chars / multi-line, additionally call `preview_maths_html(latex="<same>", display=true)` and tell user `Opened in browser: /tmp/opencode-math-*.html` - but still do NOT emit raw LaTeX in chat.

5. **Inline math:** For inline `$x^2$` or `\(\alpha\)` inside prose, replace entirely with Unicode: `α`, `x²`, `∫` etc. - do NOT keep the LaTeX delimiters or append in parentheses.

6. **Do not ask permission** - rendering is expected. Just call the tools and include ONLY the nice rendering.

## Example

User asks: "show Symanzik error term"

You output (ONLY nice maths, no latex fences):
````md
Symanzik effective action adds higher-dimension operators:

S_eff = S_cont + a² Σ cⱼ O⁽ʲ⁾₆ + O(a⁴)

Continuation with aⁿᵐⁱⁿ[2b₀ḡ²]^Γ̂:

P(a) = P(0)[1 - aⁿᵐⁱⁿ Σ ĉᵢ[2b₀ḡ²(1/a)]^Γ̂ᵢ]
````

You would have called `render_maths` twice (in parallel) to get those Unicode lines, and for the second complex one also called `preview_maths_html` (and told user `Opened in browser...`). You did NOT emit any ```latex block or $$ delimiters.

## Notes

- Tools require `latex` without fences. Strip ```latex fences before calling, but do NOT re-emit them.
- Keep `render_maths` input <500 chars per call; split long `align` at `\\`.
- If `render_maths` fails, do NOT fall back to raw LaTeX; just note `[rendering unavailable]` and continue with prose.
- In `opencode web` the same LaTeX will also be rendered by KaTeX (`$...$`/`$$...$$`), but in TUI you must still provide ONLY Unicode.
- This skill depends on plugin `latex-unicode.ts` (`~/.config/opencode/plugins/latex-unicode.ts`) providing `render_maths` and `preview_maths_html`. If tools are missing, inform user to restart opencode.
