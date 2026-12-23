---
name: github-private-default
description: Load this skill when creating a GitHub fork, repository, or similar hosted repository, or when asked to change repository visibility. Default new GitHub repositories and forks to private unless the user explicitly requests public visibility or local-only work.
---

# GitHub private by default

Use this skill for GitHub repository creation and visibility decisions.

## Default rule

- When the user asks you to create a fork or a similar new GitHub repository, make it **private by default**.
- An explicit request for a public repository overrides this default.
- If the user asks for local-only work, do not create or modify a GitHub repository at all. Keep the checkout and branch local, with no push and no pull request.
- Do not change the visibility of an existing repository retroactively unless the user explicitly asks. In particular, do not make an existing public repository private merely because this skill is loaded.
- Do not push commits, publish branches, or open pull requests unless the user has authorized those actions.

## Creating a fork privately

1. Confirm the upstream repository and the authenticated GitHub account with `gh auth status` and `gh repo view` as appropriate.
2. Create the fork with `gh repo fork OWNER/REPO --clone=false` (add cloning options only if needed).
3. Immediately set the new fork to private:

   ```bash
   gh repo edit OWNER/FORK --visibility private --accept-visibility-change-consequences
   ```

   GitHub CLI may require `--accept-visibility-change-consequences`; do not omit it when changing visibility.
4. Verify the result rather than assuming it succeeded:

   ```bash
   gh repo view OWNER/FORK --json nameWithOwner,visibility,url
   ```

   The expected visibility is `PRIVATE`.
5. Report the repository URL and verified visibility. Keep any local feature branches unpushed unless publication was requested.

## Creating a new repository privately

Prefer passing privacy at creation time, for example:

```bash
gh repo create OWNER/REPO --private
```

Then verify with `gh repo view OWNER/REPO --json nameWithOwner,visibility,url`.

## Safety checks

- Check whether the repository already exists before creating or editing it.
- Never expose credentials, tokens, or private source code in commands, logs, or search queries.
- If a visibility command fails, report the failure accurately and verify the current state before retrying.
- If the user says "local", "just for myself", or "don't publish", treat that as a prohibition on remote creation and publication, not merely a request to avoid pushing commits.
