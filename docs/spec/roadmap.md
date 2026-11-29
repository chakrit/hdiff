---
status: accepted
---

# hdiff roadmap

Track project tasks in this repository's Markdown. This roadmap owns the backlog.
[Architecture](architecture.md) owns product and engineering contracts;
[performance](performance.md) owns preparation and measurement contracts.

## Completed delivery

- Strict, loss-preserving unified-diff parsing, safe finite output, quiet broken-pipe
  handling, Git metadata-only sections, and ANSI-colored input.
- Ratatui rendering with CROSSTERM terminal lifecycle, compact file-list and diff panes,
  low-contrast styling, full-width change backgrounds, and muted shortcut hints.
- Vertical movement, file rotation and its shifted inverse, resize redraw, unified /
  vertical / stacked layout cycling, aligned change rows, character detail, adjustable
  context, and synchronized bounded horizontal movement.
- Preparation measurement, profiling, and reproducible comparisons. Raw optimization
  results and provenance are in `bench/results/kubernetes/`.
- User-level Git diff-pager installation with configuration backup, `--help`, and
  `--version`.
- Silent zero-byte viewer input and producer-independent surrounding text, including
  explicit `git show` piping; [Git command compatibility](../vendor/git-command-output.md)
  records the completed compatibility assessment and its supported/deferred findings.
  No additional pager registration is recommended.
- Source-preserving style partitions and full-payload character detail for unmatched
  additions/deletions in every layout, as specified in
  [lossless rendering](architecture.md#lossless-and-safe-rendering) and the
  [view model](architecture.md#view-model).
- Test suite and benchmark drivers: the `Tui` loop behind `src/lib.rs`, the in-process
  `live` test target replacing the tmux SMOKE captures, `--bench <driver>` (`prepare`,
  `stages`, `movement`), and `bench/fixtures.sh`; see
  [interactive loop](architecture.md#interactive-loop),
  [benchmark drivers](performance.md#benchmark-drivers), and the
  [testing guide](../guides/testing.md).
- Responsive movement: the worst `bench/fixtures.sh` movement step fell from 216.9 ms to
  0.19 ms through constant-time context visibility, cached layout splits, direct row
  writing, stored scroll extents with visible-row offsets, and static frame chrome.
  Closed at `0521119` with mean steps of 141, 183, and 129 µs (unified, vertical,
  stacked); the 30–60 µs goal is not pursued. Per-slice results are in
  [performance](performance.md#constant-time-context-visibility).
- Leading indentation: leading tabs rendered without width; 2-column tab expansion
  fixed it, with live regression checks in every layout and detail mode.
- File tree sidebar per the [file tree](architecture.md#file-tree) contract: files named
  by their shared path suffix under directory headings, top-level files first and
  otherwise in input order, one state marker per file (copies `+` at the new path).
  Human check passed through `./git.sh` on 2026-10-04; the Kubernetes `labels` stage
  adds 0.03–0.09% retired instructions per range.
- Session-local row wrapping toggled with `w`, starting disabled, per the
  [view model](architecture.md#view-model); human check passed on 2026-10-12.
- Continuity markers in a one-cell frame around each diff pane (one side marker per
  clipped side, dimmed separator tone) and frame rows on the file list, per the
  [continuity marker](architecture.md#continuity-markers) contract; human check passed on
  2026-10-14.
- Recursive `-r` comparison and `-` stdin operands per the
  [input contract](architecture.md#input-contract), and a usage error for piped standard
  input combined with file operands that do not read it. Comparisons pass `-N` and show
  output that holds only surrounding text.
- Controlling-terminal drawing with finite fallback per the
  [input and terminal boundary](architecture.md#input-and-terminal-boundary): drawing goes
  to `/dev/tty` through a staged session restored in reverse order; human check passed on
  2026-10-16.
- Interactive-loop input and mode refactor: session events (interrupt, resize) are
  separate from bound commands, so no mode can intercept them; one exhaustive transition
  consumes the destination a terminal-independent navigation unit builds per event; the
  keymap popup is drawn from the key bindings; and bounds and drawing share one pane
  geometry, per the [core model](architecture.md#core-model) and
  [viewport coordinates](architecture.md#viewport-coordinates). Every existing unit and
  live test passed with its assertions unchanged.

Automated checks (formatting, Clippy, `cargo test --locked` including the `live` target)
and human terminal checks passed for every delivered slice. Historical delivery plans
and verification records are preserved in `.ace/spec-cleanup-roadmap-before.md` in
gz44's checkout and in Git history.

## Preparation optimization

The performance pass (product slice 2) replaced eager preparation with streamed loading
and hdiff's own highlighter, per the
[preparation boundary](performance.md#preparation-boundary). The remaining steps are in
the build order under product slice 2. Each slice requires its specification amendment,
tests, verification, audit, and commit under the [performance contract](performance.md).

## Deferred work

Git integrations beyond user-level Git diff-pager installation remain deferred.

- [ ] Combined merge diffs: assess Git's multi-parent patch format and an appropriate
  display model in a later task. Deferred by the user; support is not an acceptance
  requirement or prerequisite for the empty-input and Git-paging QoL work.
- [ ] Session-local diff contrast levels `none`, `low`, `high`, and `max`, independent of
  line-versus-character granularity; `low` is the only palette until then.
- [ ] Make the tab-stop width configurable; it is fixed at 2 columns.
- [ ] Design configurable defaults: the user sets view-preference defaults, such as
  wrapping, in a configuration file.

## Later work

### Investigate live reload from git diff

- [ ] Investigate whether hdiff can reliably identify invocation through `git diff`
  and retain enough producer context to rerun the comparison when files change.

Assess what invocation and repository information reaches the pager, whether diff
arguments and revision/index/worktree choices can be recovered, and how stdin-only
input limits a faithful re-diff. Report feasibility and constraints for watching
changes and reloading the diff. This task authorizes investigation only; live-watch
implementation remains unapproved.

### Unicode, CJK, and Asian scripts

- [ ] Assess and complete support for Unicode, CJK, and other Asian scripts, such as Thai
  with its combining vowel and tone marks. Verify that wide and combining characters
  measure, wrap, and highlight correctly, and that the side-by-side divider stays aligned.

### Smooth scrolling

- [ ] Add smooth scrolling. Not yet planned.

### Theme support

- [ ] Add theme support. Not yet planned.

### Product slices

1. Shortcuts: the `? help` hint below the file list, `e` to show and hide the file list,
   with the hint floating in a box while the list is hidden, and the grouped `?` keymap
   popup, per the [interaction model](architecture.md#interaction-model) and [keyboard
   bindings](architecture.md#keyboard-bindings).

   Human check: in every layout, hide and show the file list with `e` and confirm the diff
   widens and narrows while the middle line stays put; confirm the `? help` box shows only
   while the file list is hidden; open the popup with `?`, confirm its groups scan easily
   and other keys except `Ctrl-C` do nothing, and close it with `?`, `Esc`, and `q`
   without exiting.

2. Performance pass covering movement and preparation, under the
   [performance contract](performance.md).

   Build order, per [technology direction](architecture.md#technology-direction) and the
   [preparation boundary](performance.md#preparation-boundary):

   - [x] The streamed-loading, file-list, `X` file, and target decisions written into
     the [architecture](architecture.md) and [performance](performance.md) specs.
   - [x] hdiff's own scanner with the Go language table, replacing Tree-sitter in the
     styling chain; measured on the Kubernetes benchmark.
   - [x] Rust, C, JavaScript, and Python tables; Tree-sitter leaves the binary.
   - [x] Streamed loading: worker, key-reader, and main threads over one channel; a
     diff parser that accepts input in pieces and resumes after errors; pages that grow
     one hunk at a time; the screen opening at the first file header; the
     dynamic file list and `Tab` behavior. Fixed start-up costs are measured early
     against the 4 ms budget.
   - [x] Measurement drivers for the three loading [targets](performance.md#targets).
   - [x] The Tree-sitter second pass with compiled-in grammars, in this order:
     - [x] The second-pass decisions written into the [architecture](architecture.md)
       and [performance](performance.md) specs.
     - [x] The `vendor/nvim-treesitter/` submodule, the Neovim generator, and its first
       output for Go with the `vendor/tree-sitter-go/` submodule.
     - [x] Language selection on the generated table; scanner tests stay green
       unchanged.
     - [x] Go compiled in as a Cargo path dependency; clean build time measured.
     - [x] The highlighter thread, in-place syntax replacement, and capture fold; Go end
       to end.
     - [x] The remaining starter languages in batches, with build time and binary size
       per batch: 39 grammars compiled in; clean release build on a Mac worker 24.4 s
       to 40.2 s and binary 4.12 MB to 88.00 MB across four batches. The rest stay
       scanner-only per [technology direction](architecture.md#technology-direction).
     - [x] `first-frame` and `loading` within targets with the pass on; a diagnostic
       for hunk-to-restyle latency; Kubernetes retired instructions for the first pass
       unchanged. Results in
       [Tree-sitter second pass](performance.md#tree-sitter-second-pass).
   - [x] The remaining mainstream language tables, in batches.

   Human check: open TOML, Markdown, and JSON changes and verify syntax detail remains
   readable across unified, vertical, and stacked layouts.

3. Add implicit Tree-sitter semantic strategies with textual fallback.

   Human check: open supported and unsupported source files in the same diff. Supported
   files gain semantic detail when available; unsupported files remain readable with
   textual diffing, and neither case changes the selected layout unexpectedly.

4. Refine highlighting coverage and additional navigation after the core interaction is
   stable.

   Human check: exercise every displayed shortcut on a mixed-language diff and verify that
   the help hint and keymap popup match the key behavior, additions and deletions remain
   distinguishable, and low contrast remains readable without saturating the whole
   terminal.

5. Add search mode entered with `/`, with `n` selecting the next result and `p` selecting
   the previous result.

   Human check: search a multi-file diff, verify every match is reachable in both
   directions with `n` and `p`, and confirm the selected result remains visible in its
   file and viewport.

## Working rule

Get docs up to date before implementation.

## Explicit non-goals for this phase

- No remote publication.
