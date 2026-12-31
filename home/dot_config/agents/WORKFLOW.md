# Workflow

How I take a change from an idea to `main` with agents.

## Branches

Development is trunk-based on `main`. Each task has its own branch from a fresh `origin/main`, named
`<username>/<topic>`.

## Worktrees

One task gets one worktree and one branch. A second task in flight gets its own worktree, never a branch switch in the
checkout under review. The main checkout stays on `main`.

Worktrees live in `~/code/projects/worktrees/<repository>-worktrees/<topic>`. These shell commands manage them:

| Command                        | Does                                                                   |
| ------------------------------ | ---------------------------------------------------------------------- |
| `gwa <topic>`                  | Creates the worktree if needed, installs the project and moves into it |
| `claudew <topic>`              | Does the same, then starts Claude                                      |
| `rexw <topic>`, `rexc <topic>` | Open the worktree in a new Rex session, without and with Claude        |
| `gwo <topic>`, `gwo main`      | Moves into a worktree that exists, or into the main checkout           |
| `gwo`                          | Picks one of them from a list                                          |
| `zd <project>`, `zd .`         | Opens a project and its worktrees together in Zed                      |
| `zd`                           | Picks the project from a list                                          |
| `gwl`, `gwp`                   | List worktrees and clean up after deleted ones                         |
| `gwrm <topic>`                 | Removes the worktree, then the branch once its pull request is merged  |

- **Install, never copy.** Package stores are shared, so installs are fast. Secrets come from Doppler.
- **Add the port offset.** Each worktree sets `WORKTREE_PORT_OFFSET`. Add it to every default port so that servers in
  different worktrees never collide.

## Review Loop

1. The agent implements the change with tests and runs every check until it passes.
2. A clean subagent reviews the change set. The arxitect reviewers review architecture and API changes.
3. The agent reports every finding, fixes the ones it agrees with, then hands off with a summary and a suggested commit
   message.
4. I review the code and stage it along the way.
5. I commit, or ask the agent to.

## Commits

- **Keep each commit self-contained.** It does one thing, builds and passes every check on its own.
- **Start with exactly one lowercase tag.** It names the top-level module that changed, such as `[python-core]`, or
  `[repository]` for root configuration and docs. A change that spans two modules becomes two commits.
- **Follow Chris Beams' seven rules:**
    1. Separate the subject from the body with a blank line.
    2. Keep the subject under 50 characters.
    3. Capitalize the subject.
    4. Do not end the subject with a period.
    5. Use the imperative mood in the subject.
    6. Wrap the body at 72 characters.
    7. Explain what and why in the body, not how.

## Landing

History is linear. Every change lands by rebase through a pull request, and nothing creates a merge commit.

1. Commit in the worktree.
2. Rebase onto a fresh `origin/main` with `git pull --rebase`, or `gpr` for short.
3. Prove that every commit passes on its own with `git rebase --exec '<checks>' origin/main`.
4. Push the branch and open a pull request.
5. Once the checks pass, land it with `gh pr merge --rebase`.
6. Clean up with `gwrm <topic>`.

To land only some commits, cherry-pick them onto a new branch from `origin/main` and open a pull request from it.
