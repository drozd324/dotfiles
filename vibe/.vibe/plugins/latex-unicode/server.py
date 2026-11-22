#!/usr/bin/env python3
"""latex-unicode MCP stdio server for Vibe.

Port of the OpenCode latex-unicode.ts plugin: exposes a `render_maths` tool
that renders LaTeX math to Unicode plain text for terminal display.
Stdlib only; implements the MCP stdio transport (newline-delimited JSON-RPC).
"""
import json
import re
import sys

GREEK = {
    "\\alpha": "α", "\\beta": "β", "\\gamma": "γ", "\\delta": "δ",
    "\\epsilon": "ε", "\\varepsilon": "ε", "\\zeta": "ζ", "\\eta": "η",
    "\\theta": "θ", "\\vartheta": "ϑ", "\\iota": "ι", "\\kappa": "κ",
    "\\lambda": "λ", "\\mu": "μ", "\\nu": "ν", "\\xi": "ξ", "\\pi": "π",
    "\\rho": "ρ", "\\sigma": "σ", "\\tau": "τ", "\\upsilon": "υ",
    "\\phi": "φ", "\\varphi": "ϕ", "\\chi": "χ", "\\psi": "ψ",
    "\\omega": "ω", "\\Gamma": "Γ", "\\Delta": "Δ", "\\Theta": "Θ",
    "\\Lambda": "Λ", "\\Xi": "Ξ", "\\Pi": "Π", "\\Sigma": "Σ",
    "\\Phi": "Φ", "\\Psi": "Ψ", "\\Omega": "Ω",
}

SUP_MAP = {
    "0": "⁰", "1": "¹", "2": "²", "3": "³", "4": "⁴", "5": "⁵",
    "6": "⁶", "7": "⁷", "8": "⁸", "9": "⁹", "+": "⁺", "-": "⁻",
    "=": "⁼", "(": "⁽", ")": "⁾", "n": "ⁿ", "i": "ⁱ",
}
SUB_MAP = {
    "0": "₀", "1": "₁", "2": "₂", "3": "₃", "4": "₄", "5": "₅",
    "6": "₆", "7": "₇", "8": "₈", "9": "₉", "+": "₊", "-": "₋",
    "=": "₌", "(": "₍", ")": "₎", "a": "ₐ", "e": "ₑ", "i": "ᵢ",
    "o": "ₒ", "u": "ᵤ", "n": "ₙ", "x": "ₓ",
}


def latex_to_unicode(src: str) -> str:
    s = src

    # Common greek
    for k, v in GREEK.items():
        s = s.replace(k, v)

    # Operators
    s = re.sub(r"\\sum\b", "Σ", s)
    s = re.sub(r"\\prod\b", "∏", s)
    s = re.sub(r"\\int\b", "∫", s)
    s = re.sub(r"\\infty\b", "∞", s)
    s = re.sub(r"\\cdot\b", "·", s)
    s = re.sub(r"\\times\b", "×", s)
    s = re.sub(r"\\pm\b", "±", s)
    s = re.sub(r"\\approx\b", "≈", s)
    s = re.sub(r"\\neq\b", "≠", s)
    s = re.sub(r"\\leq\b", "≤", s)
    s = re.sub(r"\\geq\b", "≥", s)
    s = re.sub(r"\\to\b", "→", s)
    s = re.sub(r"\\rightarrow\b", "→", s)
    s = re.sub(r"\\left\b", "", s)
    s = re.sub(r"\\right\b", "", s)
    s = re.sub(r"\\mathrm\{([^}]*)\}", r"\1", s)
    s = re.sub(r"\\text\{([^}]*)\}", r"\1", s)
    s = re.sub(r"\\operatorname\*?\{([^}]*)\}", r"\1", s)
    s = re.sub(r"\\Tr\b", "Tr", s)
    s = re.sub(r"\\ell\b", "ℓ", s)
    s = re.sub(r"\\hbar\b", "ℏ", s)

    # Fractions: \frac{a}{b} -> (a)/(b); run twice for nested fracs
    s = re.sub(r"\\frac\s*\{([^{}]*)\}\s*\{([^{}]*)\}", r"(\1)/(\2)", s)
    s = re.sub(r"\\frac\s*\{([^{}]*)\}\s*\{([^{}]*)\}", r"(\1)/(\2)", s)

    # sqrt and boxed
    s = re.sub(r"\\sqrt\s*\{([^{}]*)\}", r"√(\1)", s)
    s = re.sub(r"\\sqrt\s*\[([^\]]*)\]\s*\{([^{}]*)\}", r"√[\1](\2)", s)
    s = re.sub(r"\\boxed\s*\{([^{}]*)\}", r"[\1]", s)

    # Subscript/superscript
    s = re.sub(
        r"\^\{([^{}]+)\}",
        lambda m: "".join(SUP_MAP.get(c, "^" + c) for c in m.group(1)),
        s,
    )
    s = re.sub(r"\^([A-Za-z0-9])", lambda m: SUP_MAP.get(m.group(1), "^" + m.group(1)), s)
    s = re.sub(
        r"_\{([^{}]+)\}",
        lambda m: "".join(SUB_MAP.get(c, "_" + c) for c in m.group(1)),
        s,
    )
    s = re.sub(r"_([A-Za-z0-9])", lambda m: SUB_MAP.get(m.group(1), "_" + m.group(1)), s)

    # Clean up braces, collapse whitespace
    s = re.sub(r"[{}]", "", s)
    s = re.sub(r"\s+", " ", s)

    # begin/end blocks, alignment, line breaks
    s = re.sub(r"\\begin\{[^}]+\}", "", s)
    s = re.sub(r"\\end\{[^}]+\}", "", s)
    s = s.replace("&", "  ")
    s = re.sub(r"\\\\", "\n", s)

    return s.strip()


TOOLS = [
    {
        "name": "render_maths",
        "description": (
            "Render LaTeX math to Unicode for terminal display (like Lean "
            "pretty printer). Input is raw LaTeX without fences. Returns "
            "Unicode approximation. Use this when user asks to see math "
            "rendered."
        ),
        "inputSchema": {
            "type": "object",
            "properties": {
                "latex": {
                    "type": "string",
                    "description": "Raw LaTeX string, e.g. \\frac{a}{b} or S_{\\text{eff}} = ...",
                }
            },
            "required": ["latex"],
        },
    }
]


def handle(msg):
    method = msg.get("method")
    mid = msg.get("id")
    params = msg.get("params") or {}

    if method == "initialize":
        return {
            "jsonrpc": "2.0",
            "id": mid,
            "result": {
                "protocolVersion": params.get("protocolVersion", "2025-06-18"),
                "capabilities": {"tools": {}},
                "serverInfo": {"name": "latex-unicode", "version": "1.0.0"},
            },
        }
    if method == "notifications/initialized" or method is None:
        return None
    if method == "ping":
        return {"jsonrpc": "2.0", "id": mid, "result": {}}
    if method == "tools/list":
        return {"jsonrpc": "2.0", "id": mid, "result": {"tools": TOOLS}}
    if method == "tools/call":
        name = params.get("name", "")
        args = params.get("arguments") or {}
        if name == "render_maths":
            latex = str(args.get("latex", ""))
            try:
                uni = latex_to_unicode(latex)
                text = "LaTeX: %s\nUnicode: %s" % (latex, uni)
            except Exception as exc:  # pragma: no cover
                return {
                    "jsonrpc": "2.0",
                    "id": mid,
                    "result": {
                        "content": [{"type": "text", "text": "render_maths error: %s" % exc}],
                        "isError": True,
                    },
                }
            return {
                "jsonrpc": "2.0",
                "id": mid,
                "result": {"content": [{"type": "text", "text": text}]},
            }
        return {
            "jsonrpc": "2.0",
            "id": mid,
            "error": {"code": -32602, "message": "unknown tool: %s" % name},
        }
    if mid is not None:
        return {
            "jsonrpc": "2.0",
            "id": mid,
            "error": {"code": -32601, "message": "method not found: %s" % method},
        }
    return None


def main() -> None:
    for line in sys.stdin:
        line = line.strip()
        if not line:
            continue
        try:
            msg = json.loads(line)
        except ValueError:
            continue
        if not isinstance(msg, dict):
            continue
        resp = handle(msg)
        if resp is not None:
            sys.stdout.write(json.dumps(resp) + "\n")
            sys.stdout.flush()


if __name__ == "__main__":
    main()
