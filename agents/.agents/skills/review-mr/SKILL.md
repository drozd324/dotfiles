---
name: review-mr
description: Review code changes in a PETSc GitLab merge request and report findings to stdout, and to ai-review.html. Use when the user asks to "review this MR", "review MR <number>", or "look at MR !N", and wants the review printed (not posted as comments).
argument-hint: <MR_IID | empty for current branch>
---

Reviews the **remote MR state**, not local `HEAD`.

`MR_IID` is the merge request number supplied by the user, if any.

## Identify and fetch
Read and follow `identify.md` in this skill directory (Sections 1–2) to fetch the
merge request, check for drift, and repeat its warnings.

## Review
Read and follow `review-procedure.md` in this skill directory (Sections 3–5) to
read the diff, classify findings, verify each one, and compose the report.

## Write report
Read and follow `review-report.md` in this skill directory.
