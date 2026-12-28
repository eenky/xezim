# xezim — Development Guide for AI Coding Agents

This file is read by coding agents at the start of every session. It is
**operational**: how to build and test, where things live, and what must not
break. This is the `xez` fork (`FORK.md`): the bytecode compiler, the
event-driven simulator and the `xezim` command line, with the preprocessor,
parser, elaborator and 4-state value model in the directory `xezim-core/`; read
`xezim-core/AGENTS.md` before changing anything there. If a fact here
conflicts with the code or the test suite, they win; fix this file in the
same change.

## What lives where

| Symptom | Owner |
|---|---|
| Parse or preprocessor error, AST shape | xezim-core (`xezim-parser/`) |
| Types, widths, parameters, port binding, legality at elaboration | xezim-core (`src/elaborate.rs`) |
| Value arithmetic, X/Z propagation, `$bits` | xezim-core (`src/value.rs`) |
| Wrong value at run time, scheduling, processes, classes, randomization | here (`src/compiler/`) |
| Command line, design cache, second-pass lint errors | here (`src/main.rs`, `src/*_lint.rs`) |

The simulator runs the **elaborated** design, so most wrong-result bugs are
here even when the construct looks like a front-end feature. Reproduce first,
then decide which repository owns the fix.

## Repository map

```
src/main.rs                    command line, design cache, run driver
src/cli_compat.rs              other simulators' command-line spellings
src/cli_files.rs               options that read their values from a file
src/lib.rs                     library API: simulate(), simulate_multi(), design-cache key
src/env_vars.rs                registry of every XEZIM_* variable (--show-env-avail)
src/should_fail_lint.rs        second-pass lint for illegal constructs (--compile)
src/type_lint.rs, hier_ref_lint.rs   assignment-compatibility and hierarchical-name checks
src/compiler/bytecode.rs       bytecode compiler for processes and continuous assigns
src/compiler/simulator.rs      simulator state and shared types
src/compiler/simulator/        execution by responsibility: event_loop, processes, edges,
                               classes, collections, constraint_solver/rand_csp, assertions,
                               coverage, DPI/VPI, checkpoint, timing_checks, ...
src/compiler/jit.rs, aot.rs    native compilation (feature `jit`)
src/compiler/fst_sink.rs       FST waveform writer
include/                       svdpi.h, vpi_user.h, sv_vpi_user.h, the UVM DPI driver
tests/<suite>/main.rs               integration suites (one test binary per suite)
docs/                          user guide and topic guides
scripts/                       PGO build, UVM DPI build, upstream sync
xezim-core/                    the front end (parser, elaborator, values)
FORK.md                        what this fork changes, and its upstream revisions
```

## Build and test

Rust 1.100 MSRV, edition 2024. See `docs/building.md` for requirements and
the profile-guided build.

Native C/C++ builds use Clang and LLVM archive tools. Install `clang`,
`clang++`, `llvm-ar` and `llvm-ranlib` on `PATH`. Linux x86_64 Rust links
use Clang with the Rust toolchain's bundled LLD.

```bash
cargo build --release                          # target/release/xezim (thin LTO)
cargo test --no-fail-fast                      # default CI suite
cargo test --features vhdl-tests --test vhdl   # optional VHDL suite
cargo test --release --test <suite> <name>     # one suite, filtered by test name
cargo test --features jit --test <suite> <name>  # with the native backend
./target/release/xezim repro.sv --no-cache     # run a design; --no-cache while bisecting
```

- See `CONTRIBUTING.md` for the suite list. Put a new integration test in
  `tests/<suite>/<name>.rs` and register it with `mod <name>;` in
  `tests/<suite>/main.rs`. Avoid new top-level Rust files under `tests/`
  because each adds a separate link of the simulator. Most cases call
  `xezim::simulate(src, max_time)` and check the printed lines.
- The `coverage` suite owns process-wide coverage configuration. Hold its
  `COVERAGE` lock whenever a test changes or depends on that configuration.
- Some tests spawn the built `xezim` binary. Do not rebuild the same target
  directory while a suite runs from it; use a separate `CARGO_TARGET_DIR` for
  experiments.
- CI runs the full default suite, two JIT smoke tests and the DPI tests on the
  nested-scheduler fallback and on macOS (`.github/workflows/test.yml`), plus
  an MSRV build (`msrv.yml`). The full JIT regression is manual
  (`cargo test --features jit`); JIT execution is switched on at run time
  with `XEZIM_JIT=1`.
- Use the release build for anything timing-related; a debug build is
  10–30× slower.
- For a quicker optimized build, set `CARGO_PROFILE_RELEASE_LTO=false` and
  `CARGO_PROFILE_RELEASE_CODEGEN_UNITS=16`.

## Critical invariants — do not break these

- **Determinism.** The same design, seed and flags give the same output on
  every run. Use `xezim_core::hasher::{HashMap, HashSet}` wherever iteration
  order can reach output or scheduling. Check randomization, hashing and
  scheduler changes with `+seed=1` twice and diff the outputs.
- **Cache keys move with the code they cache.**
  - `METHOD_CACHE_COMPILER_SALT` (`src/compiler/simulator.rs`): bump it on
    any change that can alter compiled-method instructions or the
    admit/decline decision for the same source, and add a line to the comment
    above it.
  - The checkpoint `MAGIC` (`src/compiler/simulator/checkpoint.rs`): bump
    its last byte when a saved state field changes type.
  - The design cache is keyed by xezim-core's `XEZIM_BYTECODE_MAGIC`, the
    crate version and the semantic salt (`src/lib.rs`); a change to a
    serialized elaboration type bumps the magic in core.
- **Every `XEZIM_*` environment variable is registered** in
  `src/env_vars.rs`. `tests/misc/env_var_registry.rs` scans both repositories
  and fails on an unregistered or stale entry.
- **Command-line flags are documented.** A new flag goes in the `--help` text,
  `docs/command-line.md` and, for a `--relax-*` switch, the relaxation table
  in `docs/user-guide.md`.
- **Hot paths.** The bytecode VM, the event loop and `Value` code run billions
  of times per simulation. For a change there, give an instruction count
  (`perf stat -e instructions`) before and after on a representative design,
  with identical output.
- **The JIT matches the interpreter.** A change to compiled or native
  execution keeps output identical with `XEZIM_JIT=1`.
- **No commercial tool names.** Expected values measured on another simulator
  are cited as "the reference simulator" in code, tests, commits, notes and
  issues; never name the product.

## Coding conventions

- snake_case, rustfmt-clean, clippy-clean.
- Explain non-obvious fixes in a comment citing the IEEE 1800-2023 section
  (`§9.3.2`), and cite the same section in the regression test's doc comment.
- User-facing errors are diagnostics or `Result<_, String>`; do not panic on
  user input.
- Prefer the smallest correct change that fixes the root cause, not the one
  testcase, and match the surrounding style.
- **Commits:** a one-line imperative subject, such as
  `Read a dynamic-array or queue element in compiled code from the live collection (§7.5, §7.10)`,
  with code and its tests in separate commits.
- **User-visible changes:** a bullet under `### Unreleased` in `NOTES.md`
  (**Correctness**, **Performance** or **Command line**).

## Coordinating agents on GitHub

When multiple agents are working on related tasks, use GitHub issues to
coordinate across hosts. Before starting, check the issue and record which
agent owns each task. Update the issue when work is blocked or changes hands.
Link related issues and pull requests, including those in the sibling repository,
so the next agent can find dependencies and test results.

A single agent may skip this coordination.

## Workflows

**Fix a wrong simulation result**
1. Cut the design to a small self-checking `.sv` (`PASS`/`FAIL` per check)
   and confirm the wrong output with `--no-cache`. `docs/DEBUGGING.md` lists
   the tracing switches.
2. Settle the expected behavior from the LRM, or from the reference
   simulator when the LRM leaves room.
3. Add a regression test that fails without the fix.
4. Fix the root cause. Probe the neighbouring forms too: other types and
   widths, compiled and interpreted paths, `XEZIM_JIT=1`.
5. Run the focused test, then the full suite.

**The fix belongs in `xezim-core/`**: the regression test usually still lives in
this repository's `tests/`.

## xezim-core in this fork

- `xezim-core/` is part of this repository, so a fix that needs both halves is
  one branch and one push. There is no revision pin.
- Run its own tests after changing it: `cargo test --manifest-path
  xezim-core/Cargo.toml` and `cargo test --manifest-path
  xezim-core/xezim-parser/Cargo.toml`.
- Mark each fork fix in `NOTES.md` with `Fork:` and list it in `FORK.md`. Take
  upstream changes only with `scripts/sync-upstream.sh`.

## Before you open a PR

- A regression test for each fix, citing the LRM section, that fails without
  the fix.
- `cargo test --release --no-fail-fast` green, with the result in the PR.
- Cache keys bumped where the invariants above require it; determinism kept.
- No unrelated refactors or reformatting of untouched code.
- If this guide is wrong (paths, commands, conventions), fix it in the same PR.

## Resources

- `xezim-core/AGENTS.md`: the library this repository builds on.
- `docs/building.md`: build, profile-guided build, "Working on xezim-core".
- `CONTRIBUTING.md`: test suites, bug reports, pull requests.
- `docs/DEBUGGING.md`: tracing, hangs, comparing with another simulator.
- `docs/command-line.md`, `docs/user-guide.md`: user-facing flags and behavior.
- `docs/xezim-skill.md`: using xezim (as opposed to developing it).
