# Issue tracker: GitHub

Issues and specs live in GitHub Issues. Use the `gh` CLI.

## Repository

Resolve the repository from `git remote -v`.
If no GitHub remote exists, ask for the target repository before issue operations.

## Operations

- Create: `gh issue create --title "..." --body-file <path>`
- Read: `gh issue view <number> --comments`
- List: `gh issue list --state open --json number,title,body,labels`
- Comment: `gh issue comment <number> --body-file <path>`
- Add labels: `gh issue edit <number> --add-label "<label>"`
- Remove labels: `gh issue edit <number> --remove-label "<label>"`
- Close: `gh issue close <number>`

Write multiline bodies to a file and pass it with `--body-file`.
Use `triage-labels.md` for triage label names.

“Publish to the issue tracker” means create a GitHub issue.
“Fetch the relevant ticket” means read the issue and its comments.

## Pull requests as a triage surface

PRs as a request surface: no.
