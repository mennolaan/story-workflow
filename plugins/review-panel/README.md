# review-panel

A Claude Code plugin for code review before and after a pull request, and for plan files. Codex (or Grok) finds. The main thread of your session judges every finding against the repo and a dated fact sheet, and presents a docket. Nothing is changed until you say so.

The plugin holds:

- `/review-panel:review-panel`: one Codex adversarial review over a prepared scope, or the stance heads in deep mode.
- `/review-panel:review-grok`: the same procedure with Grok (xAI Grok Build CLI) as the finder, for a reviewer without a Codex account or as a second model family.
- The scripts: `prepare-scope.sh` (the exact scope and its manifest, a reviewed tree for a head that is not checked out, and the base and head of an Azure Repos PR read from the PR itself), `run-adversarial.sh --default`, `run-heads.sh --deep`, `run-grok.sh --default|--deep`, `check-docket.sh` (requires the `checks:` line, proves every suggestion block replaces exactly its anchor, and writes `verdict.json` for a PR review) and `profile.sh`.
- The head library: delivery, dependency, identity, reach, falsify, parity, situate, conform, daytwo, invariants and ux.

## Requirements

- Claude Code 2.1.308 or later. Tested on 2.1.312 (2026-11-02).
- `git`, `python3` and `node` on PATH.
- For Codex deep/plan review: codex-cli 0.167.0 and access to `gpt-6.1-sol`. Its exec flags were checked locally on 2026-11-08; runner tests use fake Codex, without a paid model call.
- For default single-pass Codex review: codex-cli 0.153.4 or 0.167.0 and the Codex Claude Code plugin (`openai-codex`) companion 1.0.6. With 0.167.0 one codex binary runs both modes. The pins live in `skills/review-panel/scripts/pins.sh`.
- For `/review-panel:review-grok`: the Grok Build CLI (`curl -fsSL https://x.ai/cli/install.sh | bash`, then `grok login`) at the version in `skills/review-grok/scripts/lib.sh` (1.0.46), and network access to `cli-chat-proxy.grok.com` (allow it in a sandboxed session). Grok sends the reviewed code to xAI. The runner turns Grok telemetry and the update check off.
- Optional: `gh` or `az repos` to list the open sibling pull requests in the scope. On Azure Repos, `az` also reads a PR for `prepare-scope.sh --pr <n>`. Every `az` call passes `--org` (and `--project` where `az` takes it) from the profile or the `origin` URL, and ends after 20 s (`REVIEW_PANEL_AZ_TIMEOUT`) with a `WARN:` line.

## Install

```bash
claude plugin install review-panel --marketplace mennolaan/story-workflow
```

The marketplace is public, so the install needs no credential. Start a new session after the install. To run it from a clone, add the absolute path of `plugins/review-panel` in the clone to `env.CLAUDE_CODE_PLUGIN_DIRS` in `~/.claude/settings.json`, and do not also install it from the marketplace.

## Use it

```text
/review-panel:review-panel                          # the branch against the base ref of the profile
/review-panel:review-panel uncommitted work         # the working tree against HEAD
/review-panel:review-panel PR 84 deep               # pull request 84, the stance heads
/review-panel:review-panel plan .plans/my-plan.md   # a design review of a plan file
/review-panel:review-grok deep                      # the same, with Grok as the finder
```

Add `.claude/.review/` to the `.gitignore` of the repo. The scopes live there.

Codex deep reviews and plan reviews require **`gpt-6.1-sol`**. The runner
passes the model explicitly for every head, overriding the global Codex default,
and rejects any different `--model` value. If the model is unavailable the review
fails; it never substitutes an older Sol or Astra. Reasoning effort remains
independent. Default single-pass Codex review and the separate Grok runner keep
their own configuration. Global Codex defaults live in `~/.codex/config.toml`.

With `/story` (the story-workflow plugin), set the `review` block of `.claude/story.json`:

```json
"review": {
  "plan": "/review-panel:review-panel plan {plan} deep",
  "changes": "/review-panel:review-panel deep",
  "pr": "/review-panel:review-panel PR deep",
  "fallback": "/review-panel:review-grok"
}
```

## Sandboxed sessions

In a session with the Claude Code Bash sandbox on, the runners need more than the sandbox gives by default:

- **Codex** (`run-adversarial.sh`, `run-heads.sh`): the Codex client must reach its provider (`chatgpt.com` with a ChatGPT login) and use its own state under `~/.codex`.
- **Grok** (`run-grok.sh`): `cli-chat-proxy.grok.com:443` and `~/.grok/auth.json`.
- **A reviewed tree** (`prepare-scope.sh` for a head that is not checked out; `run-grok.sh` for every branch and plan review): `git worktree add` writes to `worktrees/` in the common git directory. In a session that itself runs in a git worktree, that directory is in the main checkout, outside the folder the sandbox lets the session write.
- **`configure-prs`**: `watch.py` writes under `~/.claude/review-watch` and calls Azure DevOps, Codex and a headless Claude.

Prefer a scoped allowance (the host, the write path) where that is enough. Otherwise run the runners outside the sandbox with `sandbox.excludedCommands` in `~/.claude/settings.json`:

```json
"sandbox": {
  "excludedCommands": [
    "/Users/me/.claude/plugins/cache/story-workflow/review-panel/0.4.1/skills/review-panel/scripts/prepare-scope.sh *",
    "/Users/me/.claude/plugins/cache/story-workflow/review-panel/0.4.1/skills/review-panel/scripts/run-heads.sh *"
  ]
}
```

- Use the installed path of the plugin on your machine, one entry per script. The path holds the plugin version, so check the entries after a plugin update.
- The entry is matched against the text of the Bash call. That is why the skills run each script as a standalone command by its bare absolute path: a quoted path, or a call with a `cd`, a pipe or a second command, was seen to run inside the sandbox anyway (reported 2026-12-01, not re-verified against Claude Code itself).
- `configure-prs` runs `python3 <path>/watch.py <subcommand>`, so its entry starts with `python3`.
- An excluded runner and everything it starts run without the sandbox. The runners source `scope.env` from the scope folder you pass.
- The exact matching rules are in the Claude Code docs: <https://code.claude.com/docs/en/sandboxing>.

A blocked run shows as `Operation not permitted` from `git worktree add`, or as a network error in `adversarial.log` or `heads/<head>.log`.

## Review teammates' pull requests (Azure DevOps)

`/review-panel:configure-prs` reviews your teammates' pull requests as they come
in, so nobody has to ask for a review. Open a session in any repo and run it:

```text
/review-panel:configure-prs
```

- It asks for the Azure DevOps URL to watch: a project
  (`https://dev.azure.com/<org>/<project>`) or repos (`.../_git/<repo>`). You
  can also pass the URLs right away. It saves them, with your identity from
  `az account show`, in `~/.claude/review-watch/config.json`, and starts polling.
- In a later session, run it again without a URL: it reuses the saved config
  and starts polling. Pass a URL to replace the config.
- A script polls every 30 minutes on weekdays from 08:00 to 18:00. It uses no
  model: the session waits at zero tokens and wakes only when an active PR that
  is not yours, not a draft and not from a pipeline identity (Build Service) has
  commits it has not reviewed.
- The session then starts one review run per PR and spends no tokens on it
  itself. The run checks out the PR and runs review-panel deep mode with 9
  Codex heads (delivery, dependency, identity, parity, situate, reach, falsify,
  conform, invariants). It then starts a headless Claude Code judge:
  `claude -p --model claude-opus-5-5 --effort medium --autocompact 500k`. The
  judge verifies the findings and posts on the PR: one inline comment per
  Blocking or Should-fix finding (at most 10) and one summary. The summary
  marks the reviewed commit, so a PR is reviewed again only after new commits,
  and then only the new changes.
- Desktop does not let a session start another session from a turn that a
  background task woke, so the judge is a headless run, not a sidebar session.
  Its log, the head outputs and the docket stay in
  `~/.claude/review-watch/scopes/`.
- The judge works in the PR checkout. It may write only its docket and run only
  read-only git commands, `watch.py threads` and `watch.py post`.
- Change the judge or the heads on the first run: `--model`, `--effort`,
  `--context-cap` (default 500k), `--max-budget-usd` (an optional spend cap per
  PR) and `--heads a,b,c`.
- It never votes, approves or completes a PR, never runs the PR's code and posts
  only comments. They post under your Azure DevOps identity and say they are
  automated.
- One poller per machine; a second session that starts one is told that another
  session is already watching. The session must stay open; a closed app or a
  sleeping Mac pauses the watch.
- Needs `az` with the `azure-devops` extension, logged in (`az login`), plus
  the review-panel requirements (Codex and its companion).

Cost: nothing while waiting. Each review is 9 Codex runs on your OpenAI account,
plus one Opus 5.5 judge run whose context is capped at 500k tokens.

## The review profile

Without a profile the panel reads CLAUDE.md and AGENTS.md for the repo rules, and runs on its generic prompts. A profile makes the finders and the judge know your project. Put it in `.claude/review-profile/` of the repo and commit it. Every file is optional. `profile.example/` in this plugin is a complete example.

| File | Read by | Holds |
|---|---|---|
| `profile.json` | the scripts | the keys below |
| `context.md` | every finder prompt | the project rules: invariants, locked decisions, what not to flag in this repo, who sees a defect |
| `judge.md` | the judge | the checks that must be green, the severity order, where PR threads live, where declined findings are answered |
| `heads/<head>.md` | that head | project detail appended to the generic head (sibling folders, the store that counts as durable), or a head of its own |

`profile.json` keys:

| Key | Default | Meaning |
|---|---|---|
| `name` | the repo folder name | the project name in every prompt |
| `baseRef` | `origin/HEAD`, else `origin/main`, else `origin/master` | the base of a branch review, and the branch for the recent-commits list of Grok |
| `prHost` | `auto` (from the `origin` URL) | `github`, `azure-repos` or `none`: how the scope lists open sibling pull requests |
| `adoOrg` | the org of an Azure Repos `origin` URL | the Azure DevOps org URL, for example `https://dev.azure.com/example-org`, passed as `--org` to every `az` call |
| `adoProject` | the project of an Azure Repos `origin` URL | the Azure DevOps project, for example `example-project`, passed as `--project` where `az` takes it |
| `harnessPaths` | none | paths added to the review harness (the profile folder, `.claude/settings.json`, `CLAUDE.md`, `AGENTS.md`). A path that ends in `/` is a folder. A change to one sets `HARNESS_CHANGED` |
| `deepHeads` | delivery, dependency, identity, parity, situate, reach, falsify | the heads of a deep review |
| `planHeads` | delivery, conform, situate | the heads of a plan review |

An unknown key, a wrong type or a bad `prHost` fails loud. `REVIEW_PANEL_PROFILE=<folder>` points at a profile outside the repo.

Print the resolved profile:

```bash
"<plugin root>/skills/review-panel/scripts/profile.sh" show
```

### One rules file for the panel and Anthropic's Code Review

Anthropic's managed Code Review reads a `REVIEW.md` at the repo root. It runs on GitHub pull requests only, and the local `/code-review` command does not read `REVIEW.md` (<https://code.claude.com/docs/en/code-review-customize.md>, read 2026-12-07). The panel does not read `REVIEW.md` either. To give both reviewers the same architecture rules, keep the rules in one file that each of them points at:

1. Put the rules in `review-architecture.md` at the repo root, one rule per line with a stable id:

   ```markdown
   # Architecture rules

   - ARCH-001: an order total is computed once, on the server.
   - ARCH-002: every external call has a timeout and a retry budget.
   ```

2. Include that file from `REVIEW.md`, for the managed review. An included file must sit at the repo root, beside `REVIEW.md`:

   ```markdown
   # Review instructions

   ## Always check

   A finding that breaks an architecture rule names the rule id.

   @review-architecture.md
   ```

3. Name the same file in `context.md` of the review profile, for the panel:

   ```markdown
   Architecture rules that bind the change: `review-architecture.md` at the repo root. Read it in full. A finding that breaks one of its rules cites the rule id and its `path:line` in that file.
   ```

4. Add both files to `harnessPaths` in `profile.json`, so a change to the rules shows up as a harness change:

   ```json
   "harnessPaths": ["REVIEW.md", "review-architecture.md"]
   ```

Keep each kind of rule in its own place:

| Rule | File |
|---|---|
| Architecture rules, with ids | `review-architecture.md` |
| What Important means, the cap on nits, what the managed review skips | `REVIEW.md` |
| What the panel's finders skip in this repo | `context.md` |
| The panel's severity order and required checks | `judge.md` |

The panel's judge owns severity, so do not copy a nit cap or a "do not report" list from `REVIEW.md` into `context.md` without reading it against the panel's own exclusions.

Limits of this convention:

- The managed review reads `REVIEW.md` from the base branch of the pull request, and resolves `@` lines only when the default branch is protected. The panel reads `context.md` and `review-architecture.md` from the checkout under review. A pull request that edits the rules is therefore reviewed by the panel under its own edit; `HARNESS_CHANGED` warns about it and does not block.
- Every finder gets the rules through `context.md`. For a dedicated conformance pass over them in a deep review, add `conform` to `deepHeads`.

## Check it

```bash
tests/review-panel-matrix.sh
```

```bash
python3 tests/configure-prs.test.py
```

```bash
claude plugin validate .
```

The matrix runs every guard against fixture repos with fake `codex`, `gh`, `az`, `curl` and `grok` binaries. No model runs and no network call is made. It takes about a minute: one case proves the 20 s bound on a hung `az` call. It exits 0 when every case passes. Each guard has a case that fails without it.

### Held-out checks of the harness

`${CLAUDE_PLUGIN_ROOT}/tests/review-panel-matrix.sh` exercises the guards
against fixture repos, with fake `codex`, `az`, `curl` and `grok` binaries.
The guards that must keep working: `prepare-scope.sh` creating a scope for
branch, uncommitted, plan and Azure Repos PR subjects (a completed PR takes
`lastMergeTargetCommit` and warns), a reviewed tree for a head that is not
checked out and `--cleanup` removing it, every `az` call carrying `--org` and
ending within the 20 s bound with a `WARN:` line; `check_scope_integrity`
refusing a missing manifest, a tampered diff, a drifted checkout, dirty
scoped files (in the reviewed tree too) and a working tree that changed after
an uncommitted scope was prepared; every runner refusing to run without a
depth flag; `run-adversarial.sh` refusing a plan scope, an unpinned codex or
companion version and a mismatching engine target; the `HARNESS_CHANGED`
flag; the profile loader refusing an unknown key and a bad `prHost`; and
`check-docket.sh` refusing a docket without a `checks:` line, accepting an
exact anchor while refusing an out-of-range anchor, a block without an anchor
line and a list-indented block, and writing `verdict.json` for a PR scope. A
change to a guard is proven by a case that fails without it.

## Known limits

- The pins are strict. A Codex, companion or Grok update stops the panel until the pin is re-verified and bumped. `REVIEW_PANEL_ALLOW_UNPINNED=1` or `REVIEW_GROK_ALLOW_UNPINNED=1` allows one run with a warning.
- The panel reads no pull request threads. The judge asks for them, so a finder never sees prior feedback.
- One run is one sample. A quiet panel means the change survived this sample, not that it is correct. The tests of the repo decide that.
- Grok has no kernel sandbox by default (`REVIEW_GROK_SANDBOX=<profile>` adds one). Its read-only state comes from the tool allowlist and a check after the run.
