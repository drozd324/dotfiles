---
name: literature
description: >
  Use when the user asks to search for, find, download, open, or recommend
  papers, textbooks, journal articles, preprints, monographs, books, websites,
  courses, tutorials, or the best resources for learning a topic; and also
  during research-scoping or prior-art discussions: "has this been done
  before?", "does a tool for X exist?", "is it worth building X?", "what is the
  state of the art / related work on X?", "who has worked on X?", "would this
  be novel?". Automatically downloads the best available PDFs into
  ~/documents/literature under an appropriate topic directory without being
  asked, writes a citation map, and opens the top resources in Firefox.
  Triggers on phrases like "best book/resource/website to learn X", "what
  should I read about X", "recommend a textbook on X", "collect these", and
  "find the literature on X", and "find the original paper / primary source
  of a cited work (possibly in the original language)".
---

# Literature and learning-resource downloader

Search for the requested literature or learning resources, download the best
available PDFs, file them under `~/documents/literature/<topic>/`, and open the
top resources as tabs in the existing Firefox window.

## When to trigger

- "find/download/get me the paper/book/article about X"
- "look for and open … (author, title, year)"
- "get the literature on …", "fetch me the preprint"
- "find me the best book/resource/website/course/tutorial for learning X"
- "what should I read to learn X", "recommend a textbook on X"
- Any request naming a paper, textbook, author + topic, or asking for the best
  resource to learn a subject
- "Find the original paper / primary source of a cited work (possibly in the
  original language)" — e.g. "find the 1931 Krylov paper in Russian"
- Research-scoping / prior-art questions: "has this been done before?", "does a
  tool for X exist?", "is it worth building X?", "what is the state of the art
  on X?", "who has worked on X?", "would this be novel?", "find the related
  work / literature on X"

## Default behavior for recommendations

When the user asks for the best resource(s) to learn something, do **not** just
reply with links and do **not** ask whether or where to save them. Treat the
request as a literature request and automatically:

1. Select the 1–3 best resources for the user's actual goal.
2. Download every resource that has a legitimate PDF into the topic directory.
3. Write a citation map in a `resources.md` file in the same topic directory
   (append if it exists). Record **every** collected resource — downloaded
   PDFs and non-PDF resources (websites, courses, videos) alike: full
   citation, URL/DOI, local filename if downloaded, and one line on why it
   is included / what question it answers.
4. Open at most the top 2–3 PDFs in Firefox, as tabs in the existing window
   (use `firefox --new-tab`, never a new window).
5. Report the saved paths and any stored URLs.

Only skip downloading a resource if no accessible PDF exists; still store its
link in `resources.md`.

## Automatic prelude mode (research scoping / prior art)

When the user is scoping a research or engineering idea rather than explicitly
asking for a download — e.g. "has this been done before?", "does this tool
exist?", "is it worth building X?", "what is the state of the art on X?",
"who has worked on X?", "would this be novel?", or any related-work / literature
survey question — treat it as a literature request too. Do all of the following
without asking:

1. **Answer first.** Give the short conceptual / prior-art answer the user
   actually wants. Collection supports the answer; it must not derail it.
2. **Curate, don't dump.** Identify the 5–15 works that genuinely support or
   contradict the claims in your answer: foundational papers, the closest prior
   art, the best review/survey, and canonical software/tool papers. Prefer
   primary sources and the most recent authoritative survey. Do not pad the
   list with tangential citations just to hit a count.
3. **Resolve to PDFs** where a legitimate one exists (see Workflow) and download
   them into a topic directory named for the research area (e.g.
   `pde-conditioning`, `uncertainty-quantification`, `graph-neural-networks`).
4. **Write a citation map** at `~/documents/literature/<topic>/resources.md`
   (append if it exists). For each entry: full citation, URL/DOI, local
   filename, and one line stating which part of the answer or which claim it
   supports. This is what makes the collection reusable as a project prelude.
5. **Open at most the top 2–3 PDFs** in Firefox, as tabs in the existing window
   (use `firefox --new-tab`, never a new window).
6. **Report briefly.** Keep the conceptual answer concise and append a short
   "Collected" list (or point to `resources.md`) with the saved paths.

If a relevant work is already somewhere under `~/documents/literature`, reuse it
and record it in the citation map instead of downloading it again. Do not enter
this mode for ordinary coding tasks that merely name a library, or when the user
says not to fetch anything.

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

5. **Open in Firefox, reusing an existing window** (never xdg-open for this
   user). Always pass `--new-tab` and never `--new-window`; run the calls
   sequentially (not as parallel background jobs) so the first invocation starts
   Firefox if needed and the rest add tabs to that same window:
   ```bash
   firefox --new-tab "<dest>.pdf"
   ```
   Do not use a bare `firefox "<file>" &` and do not launch several in parallel:
   a bare or concurrent launch can spawn a fresh window when no instance is up
   yet. `--new-tab` targets the most recently used existing window and only
   creates one if Firefox is not running at all.

6. **Report**: full path of the saved file + one line about what it is.
   If nothing downloadable was found, give the best landing/DOI links and
   open those with `firefox --new-tab` instead.

## Notes

- Always create the topic dir with `mkdir -p` before downloading.
- If the user names specific chapters/pages, still download the whole
  document and mention the chapter locations.
- Batch: multiple requested papers → download all, then open at most the top
  2–3 in Firefox sequentially with `firefox --new-tab` (tabs in the existing
  window), to avoid both window spam and tab spam.
- Keep search queries precise: "author title year pdf", plus site hints
  like `arxiv` or the author's institution.
- Deduplicate before downloading: check the target topic directory for an
  existing file matching the author/title/year and reuse it.
- `resources.md` is the canonical bibliography for a topic. Keep it current and
  one-line-per-entry; add new references instead of rewriting the whole file.
- Prefer a preprint/author copy over a paywalled publisher PDF, and cite the
  version actually downloaded.
