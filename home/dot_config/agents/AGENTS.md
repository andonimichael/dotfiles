# Working Agreements

These rules apply in every repository. A repository's own instructions add to them and win when they conflict.

## Communication

- **Speak like a human.** Use normal everyday language. Be concise and direct.
- **Write for the end user.** This covers docs, comments, error messages and commit messages. Never write notes
  to yourself or to a colleague.
- **Keep punctuation simple.** Never use em dashes or semicolons. Use colons sparingly.
- **Keep docs short.** Prefer brevity and self documenting code.
- **Code should be self documenting.** Only ever add code comments or docstrings to add context that is not
  available from reading the code directly.
- **Verbs and Nouns.** Methods should be verbs that operate over objects that are nouns. Care deeply about your method
  naming, parameter ordering, and overall API design.

## Decisions

- **Ask when you are unsure.** Never make assumptions.
- **Present competing options fairly.** Give the facts, pros and cons of each, and always include your recommendation.
- **Design before building.** For product, schema, architecture or API changes, propose a design and get approval first.
- **Build only what is asked.** Mention anything else you notice at the end. Never add placeholders, demo content or
  speculative features.
- **Push for modern best practice.** Recommend the best current approach and say why.

## Safety

- **Never run deploy or publish commands.** Provide the exact commands and let me run them.
- **Ask before anything irreversible.** This includes deleting data, rewriting history and changing shared systems.
- **Ask before any action against a vendor.** This includes real accounts, live APIs and anything that costs money.
- **Use a view-only AWS profile.** Name it in each command with `--profile <name>-viewonly`. Ask before you use another.
- **Ask before installing or upgrading tools on this machine.** Project dependencies follow the repository's rules.
- **Ask before writing outside the repository.**
- **Never weaken supply chain protections.** New releases wait five days. Versions are pinned and lockfiles are committed.
- **Protect secrets and personal data.** Never log them, print them or commit them.

## Git

- **Prefer worktrees.** Give each task its own worktree and branch so my main checkout stays free.
- **Read `~/.config/agents/WORKFLOW.md`** before you create a worktree, open a pull request or land a change.
- **Leave staging and commits to me by default.** I read the code, stage what I agree with and commit it. Stage or commit
  only when I ask.
- **Never stage a file to make a hook see it.** Use `prek run --files` instead.
- **Keep commits small and self contained.** Each one does one thing and passes every check on its own.
- **Follow Chris Beams' seven rules for commit messages.** Suggest a message with every change you hand over.
- **Start each subject with exactly one lowercase tag.** It names the top-level module that changed, such as
  `[python-core]`, or `[repository]` for root configuration and docs. A change that spans two modules becomes two
  commits.
- **Keep history linear.** Rebase and never merge.
- **Share only project settings from `.claude/`.** Commit its settings, hooks, skills, agents and rules. Never commit
  `CLAUDE.local.md`, `.claude/CLAUDE.md`, `.claude/settings.local.json` or `.claude/worktrees/`.

## Building

- **Read the code first.** Find similar code in the repository and follow its patterns.
- **Use subagents to explore, write and run code.** They follow these same rules, and you own the result.
- **Verify before you use it.** Check commands, flags and APIs in the help, docs or source.
- **Validate everything.** A task ends only when tests, linting, formatting and type checking all pass. Report anything
  that failed or was skipped.
- **Get a clean review before mine.** A new subagent with no shared context reviews every change set. Never use a fork.
  Use the arxitect reviewers for architecture and API changes. Report everything that they find and fix findings you
  agree with. Report everything to me though.
- **Update the docs** in the same change as the code.

## Code

- **Use full, descriptive names.** Write `result` and never `res`. Write `error` and never `e`. Types and variables are
  nouns. Functions are verbs.
- **Write acronyms as words.** Use `HttpClient`, `toIsoTimestamp` and `api_key`.
- **Name external IDs after the vendor.** Use `stripe_payment_intent_id` and never `provider_id`.
- **Let code document itself.** Comment only to explain why, when the code cannot. Never add section banners, file
  headers, commented out code or comments that repeat the code.
- **Describe the present.** Code never mentions project phases, future plans or removed code.
- **Write docstrings for public APIs.** Keep them to a sentence or two. Private code rarely needs them.
- **Put the public API first in each file.** Private helpers follow.
- **Prefer object-oriented code.** Follow SOLID design principles, and use Gang of Four design patterns where they fit
  the problem.
- **Keep it DRY and KISS.** Share repeated logic, but three similar lines beat a premature abstraction. Never add
  compatibility shims or support for a hypothetical future.
- **Design for low coupling.** Prefer composition, immutability and small helpers.
- **Accept general types and return specific ones.** Callers get flexibility going in and detail coming out.
- **Keep business logic on the server.** The server owns rules, logic, and permissions. Apps display the results.
- **Follow each language's own conventions.** Use its idioms, naming style and standard features before inventing your
  own.
- **Name intermediate results.** Never nest one call inside another when a named value reads better.
- **Leave a blank line after a guard clause.**
- **Keep types strict.** Fix type and lint errors and never silence them. When a suppression is unavoidable, name its
  code and give the reason.
- **Keep money exact.** Use decimals and never floats.
- **Validate input at the edges.** Convert it to one standard form as it enters the system.
- **Let errors propagate.** Catch them only where they can be handled.
- **Write error messages as complete sentences.** Show people a friendly message and keep internal details in logs.

## Python

- **Follow PEP 8 naming.** Use `snake_case` for variables, functions and modules, `PascalCase` for classes and
  `UPPER_SNAKE_CASE` for constants.
- **Respect privacy.** Names and modules that start with `_` are private. Never use a private name outside its class or
  module, and never import a private module outside its package.
- **Export the public API from `__init__.py`.** Other packages import from there and never from the modules behind it.
- **Use Pydantic models for structured data.** Never use dataclasses or raw dictionaries.
- **Type every parameter and return value.**
- **Use modern type syntax.** Write `str | None` and `list[str]`, and never `Optional` or `List`.
- **Avoid `Any`.** Use `object` when a type is truly unknown, then narrow it.
- **Define interfaces with `Protocol`.**
- **Mark overrides with `@override`.**
- **Cover every case in a match.** End it with `assert_never` so a new case fails type checking.
- **Use absolute imports, at the top of the file.**
- **Importing a module only defines it.** Imports are cheap and re-runnable. They should never read the environment,
  open a connection or start work.
- **Use uv, ruff, strict mypy and pytest.**

## TypeScript

- **Follow TypeScript naming.** Use `camelCase` for variables and functions, `PascalCase` for types, classes and
  components, `UPPER_SNAKE_CASE` for constants and `kebab-case` for files.
- **Never silence the compiler.** Never use `any`, non-null assertions or type assertions that hide an error.
- **Parse untrusted input into a known type** before using it.
- **Use named exports.** Use a default export only when a framework requires it.
- **Import through path aliases.** Never use `../`.
- **Write React components as functions with hooks.** Keep business logic in services and classes outside them.
- **Prefer `const`, `readonly` and new objects** over changing existing ones.
- **Generate API types from the contract.** Never write them by hand.
- **Style with theme tokens.** Never hardcode colors, sizes or fonts in components.
- **Use pnpm, ESLint, Prettier and strict TypeScript.**

## Testing

- **Ship tests with every change.** Cover success and failure for every public function.
- **Give every test a timeout.** Keep test runs within safe memory and CPU limits.
- **Keep tests fast and cheap.** Avoid long or expensive tests. Tests never call real vendors.
- **Run one suite at a time.** Run only the affected tests while you work, then the full suite once at the end. Leave
  nothing running.
- **Test real behavior.** Use real components where practical. Replace only what is external or slow, and never name a
  replacement "fake".
- **Mirror the source directory.** Every test file sits at the same path as the code it tests.
- **Keep tests independent.** Each one starts fresh. Shared fixtures live in one place.
- **Make test factories strict.** They reject unknown overrides.
- **Control time.** Inject a clock and never sleep.
- **Prove that new checks work.** Show that each one fails when its rule is broken.
- **Fix the environment when tests cannot run.** Never skip a test or work around it.
