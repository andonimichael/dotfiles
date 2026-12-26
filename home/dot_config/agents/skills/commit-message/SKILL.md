---
name: commit-message
description: Write commit messages in the house style and split work into self-contained commits. Use when asked to write, suggest or improve a commit message, or to plan the commits for staged files, uncommitted changes or a set of work.
allowed-tools: Bash(git status *) Bash(git diff *) Bash(git log *) Bash(git show *)
---

# Commit Message

Write a message for each commit in the change you are pointed at. This skill only writes messages. Whether to stage or
commit follows what you were asked to do.

## Steps

1. Find the change. It can be the staged files, everything uncommitted or a set of work, such as a branch. When the
   request does not say, use the staged files, or everything uncommitted when nothing is staged. Read all of it.
   For everything uncommitted, use `git diff HEAD` and read the untracked files too.
2. Split it into self-contained commits. Each one does one thing in one top-level module and passes every check on its
   own. Put a commit before the ones that need it.
3. Work out why the change was made from the conversation and the diff. Ask when the reason matters and is not clear.
   Never invent one.
4. Print each message in its own code block, ready to copy. For more than one commit, list the files that go in each, in
   order. When one file belongs to several commits, say which of its changes go in each.

## Format

```
[module] Summarize the change

Explain what changed and why, when the subject cannot say it alone.
```

- **Start with exactly one lowercase tag.** It names the top-level module, such as `[python-core]`. Use `[repository]`
  for root configuration and docs. A repository's own list of tags wins.
- **Keep the subject under 50 characters,** including the tag.
- **Capitalize the first word after the tag.**
- **Leave out the period at the end of the subject.**
- **Use the imperative mood.** The subject completes the sentence "If applied, this commit will".
- **Separate the subject from the body with a blank line.**
- **Wrap the body at 72 characters.**
- **Explain what and why in the body.** The diff already shows how. Leave the body out when the subject says enough.
