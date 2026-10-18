---
name: literature
description: >
  Use when the user asks to search for, find, download, or open papers,
  textbooks, journal articles, preprints, monographs, or academic literature.
  Downloads the best available PDF and stores it in ~/documents/literature
  under an appropriate topic directory, then opens it in Firefox.
---

# Literature downloader

Search for academic literature, download the PDF, file it under
`~/documents/literature/<topic>/`, and open it in Firefox.

## When to trigger

- "find/download/get me the paper/book/ article about X"
- "look for and open … (author, title, year)"
- "get the literature on …", "fetch me the preprint"
- Any request naming a paper, textbook, or author + topic

## Workflow

1. **Search** with `websearch` (and `webfetch` on promising hits). Prefer, in order:
   - arXiv / author preprint pages / university repositories
   - Publisher DOI pages with open access
   - Author homepages (many host their own PDFs)
   - Internet Archive / libgen mirrors for out-of-print or paywalled books
     (the user's library already contains libgen-sourced files)

2. **Pick the topic directory** under `~/documents/literature/`:
   - Reuse an existing directory if it fits (`ls ~/documents/literature/`
     first — existing: amr-bem, electromag, knots, optimisation, …).
   - Otherwise create a new one: all-lowercase, hyphenated, short topic
     name (e.g. `krylov-methods`, `algebraic-topology`, `plasma-physics`).
   - Do NOT dump new files at the top level; only pre-existing loose files
     live there.

3. **Name the file** to match existing conventions:
   - Papers/preprints: `firstauthor[-secondauthor[-third]]_year_short-title.pdf`
     — authors lowercase-hyphenated, title lowercase-hyphenated, venue
     optional, e.g. `greenbaum-ptak-strakos_1996_any-nonincreasing-curve-gmres.pdf`
   - Books/monographs: `Author - Title (Year, Publisher).pdf`
     e.g. `Anne Greenbaum - Iterative Methods for Solving Linear Systems (1997, SIAM).pdf`

4. **Download** with curl, then verify it is really a PDF:
   ```bash
   curl -L --fail -A "Mozilla/5.0" -o "<dest>.pdf" "<url>"
   file "<dest>.pdf"   # must say PDF document
   ```
   On failure (HTML landing page, 403), try the next source from the
   search results. Use `wget -c` for large files that may resume.

5. **Open in Firefox** (never xdg-open for this user):
   ```bash
   firefox "<dest>.pdf" & disown
   ```

6. **Report**: full path of the saved file + one line about what it is.
   If nothing downloadable was found, give the best landing/DOI links and
   open those in Firefox instead.

## Notes

- Always create the topic dir with `mkdir -p` before downloading.
- If the user names specific chapters/pages, still download the whole
  document and mention the chapter locations.
- Batch: multiple requested papers → download all, open at most the top
  2–3 in Firefox to avoid tab spam.
- Keep search queries precise: "author title year pdf", plus site hints
  like `arxiv` or the author's institution.
