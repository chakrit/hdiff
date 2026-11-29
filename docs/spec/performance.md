---
status: accepted
---

# Performance contract

This file is authoritative for preparation, measurement, and performance optimization.

## Preparation boundary

Speed is about user perception, not about finishing a batch quickly.

`hdiff` opens its screen at the first file header and fills in content one hunk at a time
as it arrives; the file list grows as files arrive. Four threads share nothing and send
messages over standard-library channels:

- **Worker:** reads input, parses, and prepares.
- **Key reader:** reads keys and resizes.
- **Main:** owns the file list and pages, and draws, once per batch of messages.
- **Highlighter:** re-colors each finished hunk with Tree-sitter.

The scanner colors each line as it arrives. Character detail and side-by-side pairing
wait for the end of their hunk. Keys never wait on loading. No async runtime is part of
this boundary.

The Tree-sitter second pass runs on the highlighter thread. The worker sends it each
finished hunk's two sides as owned text; it sends the restyled lines' syntax spans to the
main thread, which replaces those lines' syntax in place, and the next frame shows them.
A page's rows and geometry never change, so scroll position is unaffected. Keys and the
first frame never wait on the pass; a slow grammar only delays the upgrade, and a grammar
that fails on a hunk leaves the scanner's colors.

File-list labels are derived as files arrive. Each prepared page derives only its own
rendered rows, split pairs, syntax spans, and character-detail spans.
A page's `PageRows` is the sole owner of each exact-sized immutable rendered-row buffer.
Unified and side-by-side layout projections reference those buffers.

## Benchmark drivers

`hdiff --bench <driver>` accepts the normal diff input after the driver name, runs the
named driver, prints machine-readable result lines, and exits without opening the
terminal. The whole-input drivers `prepare`, `stages` and `movement` complete the normal
preparation pass first; the streamed drivers `first-frame` and `loading` read the input as
the viewer does, through the worker thread, and draw to a 120-by-36 terminal writing to
nowhere. `--profile` does not exist. Zero-byte input still
emits valid zero-count reports. Reports are written only after successful preparation,
and input that holds no diff produces no success record.

Drivers are variants of one `bench::Driver` enum, a whole-input or a streamed driver,
behind a single entry point that runs the driver and reports. The drivers are `prepare`,
`stages`, `movement`, `first-frame`, and `loading`.

### `prepare`

The first result reports preparation time and the prepared file and record counts as
`preparation duration_ns=<integer> files=<integer> records=<integer>`.
The preparation measurement starts immediately before the shared preparation pass.
The second line has this versioned schema, with integer nanosecond durations:

```text
startup version=1 input_ns=N parse_ns=N preparation_ns=N ready_ns=N bytes=N
```

Input time includes reading stdin or the patch file, or producing a two-operand
comparison. Parse time covers unified-diff parsing. Ready time runs from immediately
before input acquisition until preparation completes, including orchestration overhead.
Reporting, terminal setup, first draw, and process teardown are excluded. Input bytes
count the complete acquired patch. Preparation time has the same meaning in both result
lines. Whole-process measurements remain separate. Prepared patch runs exclude upstream
Git production latency; reading a live pipe can include waiting on its producer.

### `stages`

`stages` executes the same preparation algorithm with explicit stage observation. Its
first line uses `diagnostic` in place of `preparation`; its startup line uses the same
schema. It then emits `profile version=1`, stage lines, and a workload line:

```text
stage name=NAME parent=preparation duration_ns=N
work hunks=N scanned_bytes=N segments=N
```

Preparation children are `labels`, `layout`, `detail`, `styling`, and `unattributed`.
Styling reads each line's syntax with hdiff's scanner and builds its styled segments.
Child durations partition their parent; parent and child durations are never summed
together. Unattributed time includes orchestration, destruction, and observer bookkeeping
outside named spans. Scanned bytes count every payload byte the scanner reads, on each
side it reads; segments count the syntax spans it gives styled records.

Normal rendering, `prepare`, and `movement` have no per-hunk clock reads or counters.
Static dispatch selects observation at preparation entry. `stages` runs are diagnostic;
their timings never enter benchmark acceptance calculations.

### `movement`

`movement` loads the prepared document into a `Tui` drawing to a 120-by-36
`Terminal<CrosstermBackend<io::Sink>>` and times each `tui.step` over a fixed `l/h/j/k`
key sequence in every layout, detail, and wrapping mode, wrapping disabled first. It emits
one line per key:

```text
movement version=2 layout=NAME detail=NAME wrap=off|on key=KEY step_ns=N
```

Step time covers input mapping, interaction transition, frame rendering, and escape
encoding into the sink. It excludes terminal event reads, PTY transport, and
terminal-emulator painting.

### `first-frame`

`first-frame` reports the time from before the input opens until the first frame is
written, and how many files that frame lists:

```text
first_frame version=1 ns=N files=N
```

### `loading`

`loading` opens the viewer on the input while a key thread presses `j` every millisecond
until the input ends, and runs until the highlighter has re-colored every hunk. It reports
a summary, then one line per key answered while files were still arriving, from the key's
send to the frame that answered it; one line per update from the worker, from its arrival
on the main thread to the frame that showed it; and one line per hunk the second pass
re-colored, from the arrival of the update holding the hunk to the frame that showed its
new colors:

```text
loading version=2 keys=N updates=N restyles=N
loading_key wait_ns=N
update_frame wait_ns=N
restyle_frame wait_ns=N
```

An update's wait starts when the main thread takes it from the channel, so time it spent
queued behind earlier messages is outside it. A restyle's wait starts at the same point
for the update that held its hunk; it is a diagnostic with no target.

## Targets

Targets are recorded here and reviewed from script output. Tests never assert timing.

| Measurement                                       | Target                          |
|---------------------------------------------------|---------------------------------|
| Launch to the first frame written (`first-frame`) | 4 ms, one 240 Hz frame          |
| Key press to redraw while the worker is busy      | 1 ms                            |
| (`loading` keys)                                  |                                 |
| A hunk's last byte to its frame written           | 4 ms                            |
| (`loading` updates)                               |                                 |
| `movement` step, worst case                       | 1 ms                            |
| Total preparation time                            | no target; a diagnostic only    |
| A hunk's arrival to its restyled frame written    | no target; a diagnostic only    |
| (`loading` restyles)                              |                                 |

Each clock stops when hdiff has written the frame; the terminal emulator's own latency is
outside it. Retired instructions along the same path remain the primary comparison metric.

The reference machine is the Mac Dagu worker that ran the measurement; each run records
its host name.

## Measurement scripts

Scripts build the release binary and drive `--bench` from outside.

- `bench/kubernetes.sh` measures and compares preparation on the Kubernetes corpus and
  writes to `bench/results/kubernetes/`.
- `bench/fixtures.sh` runs every driver over the repository fixtures and the generated
  1,024-hunk movement workload and writes raw output and a summary to
  `bench/results/fixtures/`.

`bench/results/` is ignored by Git and kept in the repository checkout on ga42. Each run
on a Dagu worker copies its results back there.

## Measurement model

### Movement workload

The movement workload is three generated Rust files with 16, 64, 256, or 1,024
seven-line hunks per file, six context records per hunk, and long replacement strings
that exercise horizontal clipping. This is a synthetic scaling workload, not a recorded
user diff.

#### Initial movement baseline

The September 11, 2026 baseline was taken by the former ignored
`measures_prepared_movement` test, which timed the bounds calculation and a 120-by-36
Ratatui test-backend redraw separately. It ran on macOS arm64
with Rust 1.98.1, release optimization, one build job, and scheduler priority 19.
The original record names `.ace/movement-baseline-final.txt` as its raw output;
that file is not available in this checkout. The imported baseline and its source
provenance are preserved in `.ace/merge-incoming-performance.md`.

Median durations across twelve measured `l/h/j/k` inputs, in milliseconds:

| Hunks per file | Layout   | Detail    | Bounds | Redraw | Combined |
|----------------|----------|-----------|--------|--------|----------|
| 16             | Unified  | Line      | 0.049  | 0.494  | 0.542    |
| 64             | Unified  | Line      | 0.178  | 0.505  | 0.684    |
| 256            | Unified  | Line      | 1.850  | 2.436  | 4.285    |
| 1,024          | Unified  | Line      | 25.847 | 28.140 | 54.062   |
| 1,024          | Unified  | Character | 25.835 | 28.499 | 54.300   |
| 1,024          | Vertical | Line      | 25.892 | 28.109 | 54.005   |
| 1,024          | Vertical | Character | 25.892 | 28.538 | 54.422   |
| 1,024          | Stacked  | Line      | 25.868 | 28.667 | 54.551   |
| 1,024          | Stacked  | Character | 25.867 | 29.023 | 54.903   |

Bounds and redraw medians are independent and need not sum to the combined median.
The largest workload has 24,576 source records across three files; navigation stays
near the top of the second file. These results establish synthetic scaling, not a
latency guarantee for a real user diff or terminal. No optimization or preparation-time
saving is claimed.

Source inspection identifies the repeated work: `Layout::shows_unified_row` scans all
rendered rows for each context row; bounds scan the selected file for both visible
count and maximum width; the frame renderer constructs both complete remaining layout
projections before clipping to the active pane. The bounds scan's roughly fourteenfold
growth from 256 to 1,024 hunks is consistent with that quadratic context lookup.

Verification passed 95 unit tests, 18 integration tests, the explicit diagnostic,
formatting, and Clippy across all targets and features with warnings denied. The final
diagnostic compilation took 9.87 seconds; the subsequent suite compiled in 0.09 seconds
and Clippy completed in 10.37 seconds. The original record references raw verification
in `.ace/movement-tests.txt` and `.ace/movement-clippy.txt`; those files and earlier
diagnostic captures are unavailable in this checkout. The first capture included
record counting in its preparation timer and was superseded by the final capture.

#### Constant-time context visibility

`PageRows` derives each rendered line's visibility once: always shown, shown within a
record distance of the nearest change in its hunk, or never shown. It also derives each
line's tab-expanded width once, so movement bounds compare stored numbers. The frame
renderer builds rows for the active layout only, from the viewport, at most one screen
tall.

`bench/fixtures.sh` on `gz44` at scheduler priority 19, worst `movement` step on the
1,024-hunk workload across all layouts, detail modes, and keys:

| Run                              | Revision                 | Worst step |
|----------------------------------|--------------------------|------------|
| `20260927T131110Z-e1f4d80-98479` | `e1f4d80`                | 216.923 ms |
| `20260927T132036Z-e1f4d80-19824` | `e1f4d80` + visibility   | 1.598 ms   |
| `20260927T132603Z-343cb84-27077` | `343cb84` + widths       | 0.441 ms   |

With visibility alone, bounds dominated the remaining step by re-expanding every
visible row's tabs to find the maximum width. Workload preparation stayed at
142–150 ms across the three runs, within run-to-run variation; the Kubernetes
preparation benchmark was not run for these slices.

#### Cached layout splits

Ratatui's `layout-cache` feature memoizes `Layout::split` instead of running its solver
every frame. The whole `--bench movement` process on the 1,024-hunk workload (96 steps,
including preparation), measured with `/usr/bin/time -lp` on `gz44` in three
baseline-candidate pairs:

| Binary           | Retired instructions (three runs)             | Mean          |
|------------------|-----------------------------------------------|---------------|
| `95ccc17`        | 3,137,491,182 · 3,141,996,319 · 3,140,215,102 | 3,139,900,868 |
| + `layout-cache` | 3,029,821,341 · 3,029,504,257 · 3,025,169,607 | 3,028,165,068 |

The mean saving is 111.7 million retired instructions per run (paired savings 107.7,
112.5, and 115.0 million), about 1.16 million per step. Elapsed cycles fell from about
663 million to 625 million. `bench/fixtures.sh` at scheduler priority 19, worst
`movement` step on the 1,024-hunk workload:

| Run                              | Revision                   | Worst step |
|----------------------------------|----------------------------|------------|
| `20260927T142023Z-95ccc17-69390` | `95ccc17`                  | 0.440 ms   |
| `20260927T142059Z-95ccc17-72599` | `95ccc17` + `layout-cache` | 0.296 ms   |

The feature adds `critical-section` to the lock file; `lru` was already present. The
Kubernetes preparation benchmark was not run: preparation renders no frame.

#### Direct row writing

Each diff row is written straight into the frame buffer, with one grapheme segmentation
of the whole expanded row, instead of a `Paragraph` per row. The row borrows prepared
text; nothing is copied into a `Line`. Same measurement as
[Cached layout splits](#cached-layout-splits):

| Binary          | Retired instructions (three runs)             | Mean          |
|-----------------|-----------------------------------------------|---------------|
| `8c4d462`       | 3,029,867,528 · 3,029,862,946 · 3,024,736,951 | 3,028,155,808 |
| + row writer    | 2,965,450,185 · 2,975,084,988 · 2,966,034,094 | 2,968,856,422 |

The mean saving is 59.3 million retired instructions per run (paired savings 64.4,
54.8, and 58.7 million), about 0.62 million per step. Elapsed cycles fell from about
622 million to 606 million. `bench/fixtures.sh` at scheduler priority 19, worst
`movement` step on the 1,024-hunk workload, from 0.296 ms:

| Run                              | Revision                 | Worst step |
|----------------------------------|--------------------------|------------|
| `20260927T142701Z-8c4d462-88695` | `8c4d462` + row writer   | 0.234 ms   |

#### Stored scroll extents

The interactive loop keeps the visible rows and widest row of the selected page, layout,
and context count, and rebuilds them only when one of those changes. Movement bounds read
the stored extent instead of rescanning the file. Same measurement as
[Cached layout splits](#cached-layout-splits):

| Binary          | Retired instructions (three runs)             | Mean          |
|-----------------|-----------------------------------------------|---------------|
| `4b8eeab`       | 2,968,316,164 · 2,967,673,289 · 2,971,913,966 | 2,969,301,140 |
| + extents       | 2,929,017,955 · 2,928,051,315 · 2,929,909,546 | 2,928,992,939 |

The mean saving is 40.3 million retired instructions per run (paired savings 39.3, 39.6,
and 42.0 million), about 0.42 million per step. `bench/fixtures.sh` at scheduler
priority 19, worst `movement` step on the 1,024-hunk workload, from 0.234 ms:

| Run                              | Revision                 | Worst step |
|----------------------------------|--------------------------|------------|
| `20260927T143503Z-4b8eeab-97473` | `4b8eeab` + extents      | 0.214 ms   |

Workload preparation read 158.7 ms in this run against 146–148 ms in the two before
it; the `prepare` driver does not build extents.

#### Static frame chrome

The file list renders borrowed labels, and only the window that fits around the
selection; the help hint is a static string; separators fill buffer cells. Same
measurement as [Cached layout splits](#cached-layout-splits):

| Binary          | Retired instructions (three runs)             | Mean          |
|-----------------|-----------------------------------------------|---------------|
| `7136b58`       | 2,929,023,090 · 2,929,609,157 · 2,929,803,546 | 2,929,478,598 |
| + chrome        | 2,915,201,921 · 2,915,378,890 · 2,911,096,224 | 2,913,892,345 |

The mean saving is 15.6 million retired instructions per run (paired savings 13.8,
14.2, and 18.7 million), about 0.16 million per step. The workload has three files, so
this does not measure the per-label saving on large corpora. `bench/fixtures.sh` at
scheduler priority 19, worst `movement` step on the 1,024-hunk workload, from 0.214 ms:

| Run                              | Revision                 | Worst step |
|----------------------------------|--------------------------|------------|
| `20260927T143809Z-7136b58-3764`  | `7136b58` + chrome       | 0.187 ms   |

#### Printable-ASCII clusters

The row writer walks a printable-ASCII row a byte per cluster and segments only other
text. Same measurement as [Cached layout splits](#cached-layout-splits), now 192 steps
per run; `--bench prepare` on the same workload is unchanged:

| Binary          | Retired instructions (three runs)             | Mean          |
|-----------------|-----------------------------------------------|---------------|
| `957c715`       | 2,684,475,583 · 2,675,009,425 · 2,668,707,957 | 2,676,064,322 |
| + clusters      | 2,574,537,555 · 2,571,878,379 · 2,564,395,865 | 2,570,270,600 |

The mean saving is 105.8 million retired instructions per run (paired savings 109.9,
103.1, and 104.3 million), about 0.55 million per step. `bench/fixtures.sh` at scheduler
priority 19 on the 1,024-hunk workload:

| Run                              | Revision                 | Median step | Worst step |
|----------------------------------|--------------------------|-------------|------------|
| `20261023T200415Z-27e045c-69473` | `27e045c`                | 0.193 ms    | 0.374 ms   |
| `20261023T213804Z-f65b056-49594` | `f65b056` + clusters     | 0.123 ms    | 0.421 ms   |

The worst step is a single outlier in both runs; the 90th percentile fell from 0.325 to
0.167 ms. The baseline fixture run is at `27e045c`, before the printable-ASCII width and
plain-text prefix slices.

### Preparation comparisons

Optimization comparisons measure the complete `hdiff` process with macOS
`/usr/bin/time -lp`. Retired instructions are the primary measurement. Wall-clock time is
not fully reliable: benchmarks run on a shared work machine. Elapsed CPU cycles, process
user and system time, preparation wall time, maximum resident set size, peak memory
footprint, page faults, and context switches are supporting evidence.

The baseline is the current commit of the hdiff repository. The candidate is that
repository's dirty tracked working tree. The benchmark records the baseline commit and a
SHA-256 digest of the candidate build-input diff; Kubernetes revisions identify only the
input corpus. Build inputs are Cargo manifests, toolchain and Cargo configuration, build
scripts, and Rust source. The candidate may contain staged or unstaged tracked changes.
The benchmark rejects untracked build inputs so the digest covers every file used by the
candidate build.

The runner also supports `--mode measure` and `--mode profile` (`--bench stages`) for a
clean or dirty current checkout. Comparison is the default mode. Measurement repeats the
current binary three times after two warmups and does not produce an improvement verdict.
Profiles run separately and preserve stage output and an OS stack sample. A stack sample
reports its sampling window and completion status and never claims whole-process coverage
when attachment or completion cuts that window short. Sampling records distinguish
captured, empty, and unavailable stacks and preserve the sampler exit status. A failed
sampler leaves the successful stage report available.

Every run preserves a manifest and raw files beneath a unique run directory, including
failed runs. Provenance includes UTC time, hardware and OS, Rust and Cargo versions, build
flags and commands, source revision and build-input diff, runner digest, binary digests,
and corpus digest and size. Both binaries use the same explicit installed stable Rust
toolchain and locked dependencies. Source and binary identity are checked across
measurement. Builds and corpus generation happen outside the timed interval, with
workloads run serially.

Each Kubernetes range warms the baseline and candidate twice, then measures three pairs
in baseline-candidate, candidate-baseline, baseline-candidate order. A pair's saving is
the baseline measurement minus the candidate measurement. The mean retired-instruction
saving must be positive and greater than the maximum absolute deviation among the three
paired savings. Mean cycle and peak-memory savings must not be negative by more than their
own maximum absolute deviations. A comparison that does not meet every condition cannot
be accepted as improved.

The paired dispersion rule is an acceptance heuristic, not a statistical confidence
interval. Cycles, instructions, or peak memory worsening beyond their paired dispersion
produce `regressed`; remaining comparisons are `inconclusive`. Missing or malformed
samples fail the run. Legacy baselines with only the preparation line remain comparable
for that metric; startup measurements are unavailable, never zero. Diagnostic records
are rejected by the benchmark reader. Raw and summary records carry their run ID.

The benchmark appends every raw sample and its order before appending the derived range
summary. Existing raw measurements are never replaced. Baseline and candidate file and
record counts must agree for every pair. Raw evidence includes inconclusive and regressed
runs; only accepted optimizations enter the optimization performance record.
Instrumentation verification and diagnostic reports retain their actual verdicts in a
separate verification record. The shared result log receives summaries only after the
entire run succeeds; a failed multi-range run retains completed ranges in its own raw
result file.

Quiet-machine wall-clock runs confirm milestone progress; routine optimization acceptance
does not depend on precise wall-clock measurement.

### Tree-sitter second pass

With 39 grammars compiled in, `bench/fixtures.sh` on `GZ44` at `e885a33`
(`20261129T081428Z-e885a33-96354`), worst case across the fixtures and the 1,024-hunk
workload:

| Measurement         | Worst    | Target |
|---------------------|----------|--------|
| `first-frame`       | 0.762 ms | 4 ms   |
| `loading` keys      | 0.266 ms | 1 ms   |
| `loading` updates   | 0.241 ms | 4 ms   |
| `loading` restyles  | 91.2 ms  | none   |

A restyle waits at least 32.6 ms: the first hunk of each language pays for loading its
grammar's parser and query. On the 1,024-hunk Rust workload the 3,072 restyles take
32.6–45.7 ms, median 41.2 ms; the mixed-language fixture adds about 20–30 ms per new
grammar.

`bench/kubernetes.sh` comparing `e885a33` against `1eb309b`, the last commit before the
second pass, on `GZ44` (run
`20261129T081601Z-1eb309b84f2311c5d87ec12d14b9a608929b2a7c-98972`). The `prepare`
driver runs the first pass only. Savings are baseline minus candidate, with their paired
dispersion:

| Range | Instructions saved     | Cycles saved          | Peak memory saved    |
|-------|------------------------|-----------------------|----------------------|
| 7/8   | 74.2 M (± 21.1 M)      | −138.0 M (± 90.9 M)   | −0.88 MB (± 0.46 MB) |
| 6/8   | 70.2 M (± 22.3 M)      | −156.6 M (± 4.0 M)    | −1.45 MB (± 0.73 MB) |
| 4/8   | 63.8 M (± 24.2 M)      | −23.2 M (± 58.1 M)    | −2.73 MB (± 0.54 MB) |

First-pass retired instructions fell by 0.08–0.12%. The runner's verdict is `regressed`
in every range: peak memory grew by 0.9–2.7 MB of about 2.2–3.3 GB, and cycles by
0.8–0.9% in the 7/8 and 6/8 ranges.

## Representative corpus

Performance measurements use a local checkout of `kubernetes/kubernetes` at a pinned
commit. The benchmark streams only Go changes from three historical ranges ending at that
commit.

The reproducible corpus is Kubernetes v1.32.0. `bench/kubernetes.sh` owns its checkout
in `hdiff-bench/kubernetes/` under the user cache directory (`$XDG_CACHE_HOME`, else
`~/.cache`) of the machine it runs on, builds the current hdiff commit in a cached linked
worktree under `target/` and the dirty candidate at ordinary scheduler priority, and
appends raw samples and summaries to `bench/results/kubernetes/results.txt`. Benchmark
commands are never de-prioritized. Each result identifies both measured hdiff states.

Let `D` be the number of first-parent edges from the repository root to the pinned commit.
The three base commits are at first-parent indices `floor(D * 7 / 8)`,
`floor(D * 3 / 4)`, and `floor(D / 2)` from the root. Diffing each base against the pinned
commit gives the final eighth, quarter, and half of the repository history respectively.

The resolved commit pairs and their results are recorded with each benchmark run. The
benchmark measures the complete preparation pass; it does not model an interactive
terminal session.

## Optimization investigation record

Completed and rejected investigations are retained below. Raw measurements and source
provenance remain under `bench/results/kubernetes/`; the earlier measurement record is
preserved in `.ace/spec-cleanup-performance-before.md` in gz44's checkout.

### Completed and rejected investigations

- **Prepared-file layout.** Each prepared file derives its rows without rebuilding the
  document-wide file list.
- **Syntax-span projection.** Span mapping begins at the first record overlapping each
  source event.
- **Sanitized source reuse.** Rendering reuses parser-sanitized source text.
- **Direct syntax-query pass.** A purpose-built public Tree-sitter query pass
  incrementally reparses each same-language old/new hunk pair and maps captures directly
  to hdiff syntax classes.
- **Line-detail omission.** Line granularity carries no character detail and does not
  retain a row-aligned empty table.
- **Shared rendered buffers.** Unified and side-by-side layout projections share each
  rendered row's exact-sized immutable byte buffer.
- **Index-owned rendered rows.** The prepared layout owns rendered rows directly; both
  layout projections carry indices instead of reference-counted row copies.
- **Tree-sitter 0.27 parser core.** Syntax preparation uses the upstream ASCII decoding
  and position-advance fast paths while retaining the public query boundary.
- **Per-file syntax projection.** Concatenating each side's hunks into one projection per
  file regressed preparation time and is rejected.
- **Printable-ASCII widths.** Text of printable ASCII measures one cell per byte without
  grapheme segmentation.
- **Plain-text line prefix.** Decoding a source line takes its leading run of characters
  that show in plain text whole, and scans only the bytes after it.
- **Styled-byte query range.** Restricting each highlight query to the bytes of its
  styled records left every span unchanged but saved under 1.1% of retired instructions,
  and peak memory regressed on one range; it is rejected.
- **Go through hdiff's scanner.** Go hunks are highlighted by hdiff's own scanner,
  reading each side's records in order, instead of Tree-sitter.
- **Every bundled language through hdiff's scanner.** Rust, C, JavaScript and Python
  follow Go onto the scanner, and Tree-sitter leaves the binary.
- **Styling scans in display order.** Styling reads each line's syntax as it builds the
  line's segments, from spans that come in order and never overlap, instead of looking
  up per-record spans and sorting and ranking overlapping ones.

## Optimization method

Optimization follows the [engineering standard](architecture.md#engineering-standard).
The [targets](#targets) are reached through successive proper refactors. Each slice
starts by understanding the actual data flow and cost, then chooses the most elegant
structural change that makes the fast path the natural implementation.

An optimization must improve the code as well as its runtime. Prepared and rendered
output remain correct because the design makes them correct. When no clean and measured
improvement exists, leave the code alone.

A saving of tens of milliseconds on a large file is perceptible and counts.

Each optimization slice reports its measured retired-instruction saving first, then its
cycle and preparation-time savings, from the benchmark comparison. Savings are derived
from the authoritative measurements; they are not stored as a second fact. A candidate
that is not accepted does not advance the optimization record.
