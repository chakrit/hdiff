# hdiff

hdiff is an interactive terminal diff viewer written in Rust 2024 (Rust 1.98.0).
It reads unified diffs from stdin or a patch file and compares file/directory operands.
It uses Crossterm and Ratatui for the terminal, similar for comparisons, and its own
data-driven scanner for syntax highlighting.

## Project orientation

`src/main.rs` owns command dispatch; `src/lib.rs` exposes the modules to tests. Input
flows through parsing and the retained document into preparation, interaction/layout,
and rendering; `src/actions/` owns effectful work.
`tests/` holds integration tests, fixtures, and `live` interaction tests; `bench/` holds
the Kubernetes preparation benchmark and the fixture measurement script.

Read `docs/spec/architecture.md` for product and engineering contracts,
`docs/spec/performance.md` for measurement contracts, `docs/spec/audit.md` before any
audit or audit repair, and `docs/spec/roadmap.md` for tasks.

## Commands and skills

- Format check: `cargo fmt --check`.
- Rust tests: `cargo test --locked`.
- Lint: `cargo clippy --all-targets --locked -- -D warnings`.
- Testing and live interaction tests: follow `docs/guides/testing.md`.
- Fixture and movement measurements: `bench/fixtures.sh`.
- Benchmark harness checks: `sh tests/benchmark-runner.sh`.
- Preparation comparisons and profiling: follow `docs/guides/kubernetes-benchmark.md`.

Load `code` for coding work. The shared skill selection is in `ace.toml`; personal
additions remain layered through ACE. Skill availability does not mean the skill has been
loaded.

## Look before proposing

Before presenting a proposal, option, or question to the user, check it against
`docs/spec/` contracts (such as POSIX `diff` and Git input compatibility) and the
current code, and work through its concrete inputs. Present only conflicts that remain
and decisions the user must make; apply standard conventions and forced answers
without raising them. Spec rules the user never gave carry no authority in discussion: trace a rule to
the user's words before arguing from it, and treat an untraced rule as a proposal.

## Git checkpoints

Commit coherent, completed slices autonomously after completing the checks required for
that work, and push them to `gh`. Do not ask for permission to commit or push; nothing
deploys on push. A force-push, merging, publishing, releasing, deploying, or any other
change to shared or external state still requires separate user authorization.

This project's AI coding environment is managed by
[ACE](https://github.com/ace-rs/ace). Run `ace` to start a coding session.
Run `ace setup` if not yet configured.

Skills and conventions are provided by the PRODIGY9 school and
are symlinked into `.agents/skills/`. Skill edits go through
symlinks into the school clone — propose changes back to the school repo
when ready. Run `ace config` or `ace paths` to debug configuration issues.

## ACE workflow

Track tasks only in repository Markdown at `docs/spec/roadmap.md`.

Continue automatically through ACE workflow steps unless the workflow names an explicit confirm
gate. Create ACE save points at useful recovery boundaries, especially before context becomes
large enough to make the work less effective; do not stop merely because an intermediate step
completed.

Report the measured retired-instruction saving for every optimization slice; measure
instruction count primarily. Wall-clock time is not fully reliable because benchmarks run
on a shared work machine.
Run the Kubernetes preparation benchmark at ordinary scheduler priority; never
de-prioritize it.

## Durable artifacts

`docs/` holds this project's durable record.

**`docs/spec/` is authoritative — read the relevant spec before working, and comply.**
It owes no justification: a rule that departs from mainstream practice, from what you
would have picked, or from what you expected is not grounds to escalate, annotate, or
re-open it. If a spec is wrong, raise it with the user and amend the spec.

**Everything settled is a `docs/spec/` amendment** — an instruction you were given, an
approach that was agreed, a library that was picked, a convention or preference that was
fixed. Write it there as it was given: the rule, at the length it was given, with no reason
supplied and no note of what it was chosen over. A one-sentence rule — "use RESTful routes"
— is a complete entry. There is no decisions log.

File new material by the gate, first match wins: third-party lookup → `vendor/`; a how-to →
`guides/`; our own design or surface → `spec/`; unsettled exploration → `scratch/` (last
resort, opened with a "not spec because ___" line). Nothing defaults to `scratch/`.

**Before writing into a `docs/` folder, read that folder's `README.md` first.** It holds the
folder's filing test, filename format, and lifecycle rules, and they are binding. Nothing
else surfaces them.

**`docs/spec/README.md` indexes every spec file — keep it current.** Read the index before
adding a spec file, so you amend the existing doc on a subject instead of writing a second
one. Adding, renaming, or retiring a file updates its row in the same change.

## Control

Applies only inside a control setup: this folder is `~/work/chakrit/hdiff` and the
org control's folder `~/work/chakrit/control` exists on this machine. If either is not
true, ignore this section; it belongs to another person's agent setup.

Inside the setup, you are `ga42:chakrit:hdiff`, a project control under
`ga42:chakrit:control`. Your standing grant (this `## Control` section in full: session
start, rule entries, rulings, ports, processes) lives in engram project
`ga42-chakrit-hdiff`, topic key `control/grant`. At session start and after a clear
or compaction, load it in full (`mem_search` the key, then `mem_get_observation` by ID)
and follow it before anything else.
