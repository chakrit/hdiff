# Tree-sitter syntax highlighting

## Tree-sitter decision

Decision date: 2026-08-20. Remove syntect completely. Use `tree-sitter`'s public parser
and query APIs with statically linked grammar crates for Rust, JavaScript, Python, Go, and
C. Keep the grammar set deliberately small until usage justifies another parser.

The syntax boundary accepts a language and a borrowed source slice and returns terminal
spans. It owns one parser, query, and query cursor per language, initializes each lazily
on first use, and uses one old-to-new projection edit to incrementally parse each
same-language hunk pair. Diff prefixes are stripped into a borrowed payload view; returned
byte ranges are translated back to display columns without allocating or copying the
source line. Unknown languages and parser errors fall back to plain text.

This is the performance shape: no runtime grammar discovery, no filesystem lookup in the
hot path, no per-line parser construction, no whole-file string copies, and no syntax-tree
work outside preparation. The document model remains independent of Tree-sitter node and
query types so the renderer can stay terminal-focused.

Tree-sitter queries assign semantic capture names such as `keyword`, `function`, `type`,
and `string`; hdiff maps those captures through the theme's `SyntaxPalette`. Grammar
crates and queries are version-pinned together. Adding a language is an explicit
dependency and registry entry, not a dynamic plugin scan.

The current dependency set is `tree-sitter 0.27.0`, `tree-sitter-rust 0.24.2`,
`tree-sitter-javascript 0.25.0`, `tree-sitter-python 0.25.0`, `tree-sitter-go 0.25.0`, and
`tree-sitter-c 0.24.2`.

## Tree-sitter safety audit

Audit date: 2026-08-20. The 0.26.12 `tree-sitter` release and the committed 33-package
closure were audited. The 0.26.13 patch release was adopted without a repeat audit at the
user's direction.  The default closure has no optional WASM or Wasmtime feature enabled.

The direct parser crates contain legitimate build scripts that compile their bundled
parser C source into the build output using `cc`; they do not download files, invoke
shells, read credentials, or write outside `OUT_DIR`. `tree-sitter-language` only
publishes WASM metadata when a WASM target is selected. No precompiled object,
shared-library, DLL, or WASM blob is shipped in the audited packages.

The runtime source closure has no networking, process execution, environment-secret reads,
persistence writes, dynamic loading, or obfuscation markers. The C sources contain no
socket, process, dynamic-loader, or memory-protection calls. FFI and `unsafe` code are
limited to the documented Rust bindings to the bundled Tree-sitter C parser library;
grammar crates expose their generated `LANGUAGE` handles through that binding.

The published artifacts were compared with the matching GitHub tags for `tree-sitter`,
`tree-sitter-c`, `tree-sitter-go`, `tree-sitter-javascript`, `tree-sitter-python`, and
`tree-sitter-rust`. Differences were limited to Cargo-generated manifests/metadata,
generated Rust bindings, and packaged C/query files expected by the crate publish
configuration; no unexplained executable payload was found.

OSV querybatch over all 33 locked crates returned zero advisories. The direct repositories
are the official Tree-sitter organization projects, with stable tagged releases matching
the audited versions. Standard-audit verdict: **GO** for the 0.26.12 releases. Continue to
pin the lockfile and keep the WASM/Wasmtime feature disabled unless it is separately
audited.

### Tree-sitter 0.27.0 triage

Audit date: 2026-09-02. Triage covered the published `tree-sitter 0.27.0` crate, not its
default-install closure or artifact-to-tag and version-to-version integrity. The
downloaded crate matched the crates.io sparse-index SHA-256 checksum
`2038684e0058edba0d17302619f62eabce4a8e11c6ac59506996a8d79848851d`.

The published crate contains no precompiled object, shared-library, DLL, WASM, or binary
blob.  Its build script reads Cargo build variables, copies its WASM symbol list into
`OUT_DIR`, and compiles the bundled Tree-sitter C source there through `cc`; it contains
no download, shell, credential, or persistence path. A capability scan found no
networking, process execution, secret-file access, dynamic loading, executable-memory
allocation, or obfuscation path in the published Rust, C, or header sources. OSV returned
zero advisories for `tree-sitter 0.27.0` at the audit date.

Triage verdict: **GO** for `tree-sitter 0.27.0` with the default `std` feature and WASM
disabled.  The unchanged grammar crates retain the previous standard-audit evidence; this
triage does not extend that evidence to newly resolved transitive versions.

### Compiled-in second pass closure

Audit date: 2026-11-04. Covers the packages `tree-sitter =0.27.0` (default features off)
and the vendored `tree-sitter-go` path dependency add to `Cargo.lock`, and the submodule
`vendor/tree-sitter-go` at `2346a3a`. Verdict: **GO**, provided `Cargo.lock` stays pinned,
builds pass `--locked`, and each grammar submodule stays at its pinned commit.

- aho-corasick 1.1.5, regex 1.13.1, regex-automata 0.4.18, regex-syntax 0.8.11, shlex
  2.0.1, streaming-iterator 0.1.9 and zmij 1.0.23 are byte-identical to the 2026-08-20
  audited lockfile. (aho-corasick later left the closure with tree-sitter's default
  features.)
- cc 1.10.0, find-msvc-tools 0.1.15, indexmap 2.14.2, serde_json 1.0.154 and
  tree-sitter-language 0.1.9 are newer than audited. Version-to-version diffs match their
  changelogs, and capability scans found no networking, secret reads, persistence writes,
  dynamic loading (except a Windows-only `kernel32.dll` lookup in find-msvc-tools), or
  encoded payloads. cc, indexmap, serde_json and zmij are build-time only.
- tree-sitter 0.27.0 matches the checksum the 0.27.0 triage recorded.
- `2346a3a` is tag `v0.25.0` plus two dependabot CI-workflow commits; every file the
  audited crates.io 0.25.0 crate ships is byte-identical in the submodule. Cargo runs only
  `bindings/rust/build.rs`, which compiles `src/parser.c` through cc.
- Checksums matched the crates.io index, published crates matched their tagged source
  (shlex 2.0.1 has no tag; its commit is on `master`), and OSV and the GitHub Advisory
  Database returned no advisories.
- Not verified: cc's changes line by line, `unsafe` soundness, tag signatures, and the
  `vendor/nvim-treesitter` submodule, which the build never reads.

### Starter grammars, batch A

Audit date: 2026-11-29, static, standard depth for the build and runtime paths. Covers
the path dependencies and submodules for bash, c, c-sharp, cpp, css, html, java,
javascript, json, python, ruby, rust and scala, each at nvim-treesitter's pinned commit.
`Cargo.lock` gained only these 13 path crates; no registry crate was added or changed.
Verdict: **GO**, on the same conditions as the Go grammar above.

- **Provenance:** every submodule is in the official `tree-sitter` GitHub organization,
  and its pinned commit is the tip of `master` or an ancestor of it.
- **Build path:** each `bindings/rust/build.rs` only compiles `src/parser.c` and any
  `src/scanner.c` through cc, prints `rerun-if-changed` and query `cfg` lines, and adds
  WASM headers only for `wasm32-unknown-unknown`. None runs processes, reads the network
  or writes outside cc's output.
- **Compiled C:** every `parser.c` includes only `tree_sitter/parser.h`. The scanners
  include only the C standard headers and their own `tree_sitter/` headers. A scan for
  sockets, process execution, dynamic loading, memory protection, environment reads and
  file access found only comments and field names. Scala's `fprintf(stderr, ...)` logging
  compiles only under its commented-out `DEBUG` define.
- **Binaries:** no tracked file is an object, library, executable or WASM blob.
- **Published crates:** each crates.io crate of the manifest's version matched the index
  checksum. Every file the crate ships matches its submodule except in four submodules
  newer than their release. cpp differs in its generated parser, the ABI-15
  `tree_sitter/` headers and its bundled query, which hdiff does not read; json in its
  grammar source and generated parser; ruby in the WASM branch and a heredoc
  serialization bounds fix; scala only in `src/parser.c`. Those differences were
  capability-scanned but not read line by line.
- **Advisories:** OSV returned none for the 13 crate versions.
- **Not verified:** generated parser tables line by line, `unsafe` soundness, and tag
  signatures.

### Starter grammars, batch B

Audit date: 2026-11-29, by the batch A method. Covers fsharp, markdown (`tree-sitter-md`),
ocaml, php and xml, the crates that hold several grammars; hdiff selects one through
its `LANGUAGE_<NAME>` constant (markdown's block grammar through `LANGUAGE`). `Cargo.lock`
gained only these 5 path crates. Verdict: **GO**, on the same conditions.

- **Provenance:** ocaml and php are in the `tree-sitter` organization, markdown and xml
  in `tree-sitter-grammars`, and fsharp in `ionide`, the F# tooling organization. Each
  pinned commit is the tip of the default branch or an ancestor of it.
- **Build path:** each build script compiles only its grammars' `parser.c` and scanner
  files (and a shared `common/` header) through cc, plus `rerun-if-changed` and query
  `cfg` lines and the WASM-only branch. markdown's file-reading `benchmark` is a `[[bin]]`
  behind its `parser` feature, which Cargo never builds for a dependency. fsharp's own
  submodules hold examples only and are not initialized.
- **Compiled C:** every generated parser includes only `tree_sitter/parser.h` and calls
  no libc function from the capability list; the scanners and shared headers matched
  none of the capability patterns.
- **Binaries:** none; php's one opaque file is `test/corpus/string.txt`, test data.
- **Published crates:** checksums matched the index. fsharp, markdown and php match
  their submodule file for file. ocaml differs only in `common/scanner.h`, a
  nested-comment depth fix, and xml in its generated parsers, ABI-15 headers and
  `xml/src/scanner.c` array clean-up fixes.
- **Advisories:** OSV returned none for the 5 crate versions.

### Starter grammars, batch C

Audit date: 2026-11-29, by the batch A method. Covers cuda, haskell, hcl, lua, objc,
svelte (`tree-sitter-svelte-ng`), toml (`tree-sitter-toml-ng`), yaml and zig, all in the
`tree-sitter-grammars` organization, each pinned at the tip of its default branch.
Verdict: **GO**, on the same conditions.

- **Build path:** each build script compiles only its `src/` parser and scanner through
  cc, plus `rerun-if-changed` and query `cfg` lines and the WASM-only branch.
- **Compiled C:** generated parsers include only `tree_sitter/parser.h` and call no
  listed libc function, including yaml's schema parsers; scanners matched no capability
  pattern (haskell's `ctr_bracket_open` is a function name).
- **Binaries:** hcl's `docs/` playground holds two WASM files and objc's Python bindings
  two `.pyc` files; their build scripts read only `src/`.
- **Published crates:** checksums matched the index. hcl 1.2.0 is not published on
  crates.io, so its source was audited without a published comparison. The others match
  their submodule except: cuda's crate also ships `node_modules/` files the submodule
  lacks; haskell differs in generated files and a lookahead temporary in its scanner;
  svelte in a bundled query; yaml in its parser and a scanner status enum and multi-line
  string condition; zig in generated files, a build script that also compiles a scanner
  when present, and bindings that no longer export bundled queries.
- **Advisories:** OSV returned none for the 9 crate versions.

### Starter grammars, batch D

Audit date: 2026-11-29, by the batch A method. Covers asm (`RubixDev`), cmake (`uyha`),
elixir (`elixir-lang`), erlang (`WhatsApp`), gleam (`gleam-lang`), kotlin (`fwcd`),
powershell (`airbus-cert`), proto (`coder3101`), r (`r-lib`), sql (`derekstride`,
crate `tree-sitter-sequel`) and zsh (`georgeharker`), each the repository
nvim-treesitter names. Verdict: **GO**, on the same conditions.

- **Provenance:** each pinned commit is the tip of the default branch or an ancestor of
  it, except sql's, which is on the `gh-pages` branch that nvim-treesitter names and
  where that repository publishes its generated parser.
- **Build path:** each build script compiles only its `src/` parser and scanner through
  cc, plus `rerun-if-changed` and query `cfg` lines and the WASM-only branch.
- **Compiled C:** generated parsers include only `tree_sitter/parser.h` and call no
  listed libc function; scanners matched no capability pattern (one scanner's
  `scan_raw_string_open` is a function name).
- **Binaries:** none; kotlin's opaque files are two PNG images and five test-corpus
  files.
- **Published crates:** checksums matched the index. kotlin 0.4.0 is not published on
  crates.io, so its source was audited without a published comparison. cmake, erlang,
  powershell, r and zsh match their submodule file for file. asm, elixir and proto differ
  only in grammar sources, generated parsers and headers; gleam adds a doc-comment token
  to its scanner and the standard build script; sql guards a `free` in its scanner and
  adds the WASM branch and query `cfg` lines.
- **Advisories:** OSV returned none for the 11 crate versions.

## Sources

- [Tree-sitter Rust bindings](https://github.com/tree-sitter/tree-sitter/tree/master/lib/binding_rust)
- [Tree-sitter query API](https://tree-sitter.github.io/tree-sitter/using-parsers/queries/4-api.html)
- [Tree-sitter 0.27.0 release](https://github.com/tree-sitter/tree-sitter/releases/tag/v0.27.0)
- [tree-sitter 0.27.0 on crates.io](https://crates.io/crates/tree-sitter/0.27.0)
