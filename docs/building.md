# Building xezim

* [Requirements](#requirements)
* [Build](#build)
* [Release container](#release-container)
* [Profile-guided build](#profile-guided-build)
* [Native compilation](#native-compilation)
* [Repository layout](#repository-layout)
* [Working on xezim-core](#working-on-xezim-core)

## Requirements

* **Rust 1.100 or newer** (the minimum supported version is checked in CI).
  Install it from https://www.rust-lang.org/tools/install.
* **Clang and LLVM tools** (`clang`, `clang++`, `llvm-ar`, `llvm-ranlib`)
  on `PATH` for native dependencies, DPI and VPI. Install `clang llvm` with
  your package manager on Linux. On macOS, install `llvm` with Homebrew and
  add `$(brew --prefix llvm)/bin` to `PATH`.

## Build

```bash
git clone https://github.com/aionhw/xezim.git
cd xezim
cargo build --release    # optimized
./scripts/build-pgo.sh   # optimized + profile-guided (recommended for release)
```

The tracked `.cargo/config.toml` selects Clang and LLVM archive tools;
`CC`, `CXX`, `AR` and `RANLIB` environment variables override these defaults.
Linux x86_64 Rust builds use Clang as the driver for Rust's bundled LLD.

The release binary is `target/release/xezim`; the profile-guided one is
`pgo-target/release/xezim`. `cargo build` without `--release` gives a debug
build, which is much slower and meant only for development.

## Release container

Release tags built by the container workflow are available at
`ghcr.io/aionhw/xezim:<version>`. Mount your design at `/work` to simulate it.
Set `XEZIM_VERSION` to a release with a published image.

```bash
docker run --rm --user "$(id -u):$(id -g)" \
  --volume "$PWD:/work" "ghcr.io/aionhw/xezim:$XEZIM_VERSION" \
  --simulate -s top top.sv
```

The Linux image includes the simulator and the DPI and VPI headers. Compile
native DPI and VPI libraries separately for the image's architecture before
loading them. To build from your checkout, run `docker build -t xezim:local .`.

GitHub creates new packages with private visibility. After the first
publication, set the package visibility to public to allow anonymous pulls.
[GitHub Container Registry documentation](https://docs.github.com/en/packages/working-with-a-github-packages-registry/working-with-the-container-registry)

## Profile-guided build

`./scripts/build-pgo.sh` instruments the release build, trains it and
rebuilds with the profile. It is the build to ship or benchmark with.

Run **without arguments** it trains on a bundled set — the `tests/perf`
shape designs, the `scripts/pgo-train` designs and the `xezim-bench`
workloads — which takes a few minutes on top of two release builds. Measured
against a plain release build of the same sources (interleaved, same
machine, host instructions): a C906 SoC CoreMark −0.4% to −0.7%, a C910 SoC
CoreMark −0.3% to −0.7%, and a loop-heavy DRAM-model stress −12%. Output is
bit-exact. The bundled trainer covers the executors and the scheduler; what it
cannot know is *your* design's hot mix, so the SoC gain is modest.

`PGO_TARGET_DIR` selects the build directory (default `pgo-target`). Raw
profiles, `merged.profdata`, training logs and toolchain/flag metadata stay
in its `profile` subdirectory; `PGO_PROFILE_DIR` can select another location.
Each new training run replaces only the generated raw profiles. Caller
`RUSTFLAGS` or `CARGO_ENCODED_RUSTFLAGS` are retained with Cargo's usual
precedence, and the PGO flag is appended. The local build wrapper also
selects this machine's CPU when encoded flags are used.

Run **with a training command** (`./scripts/build-pgo.sh xezim --simulate …`,
the binary path is substituted) it trains on that run instead. A profile
trained on the workload itself is worth far more — the C906 memcpy
benchmark:

| | instructions | wall |
|---|---|---|
| release | 176.92 B | 51.5 s |
| **PGO, trained on the run** | **151.31 B (−14.5%)** | **44.0 s (−14.6%)** |

— and it generalizes: a C906-trained profile gave Ibex −11.1% instructions
against −10.6% for an Ibex-trained one. Budget for the instrumented run,
though: the instrumented binary is far slower than release, so train on a
short run (one benchmark iteration, a few hundred thousand cycles), not the
full-length one. An unrepresentative trainer can *deoptimize* the paths you
care about.

Two more measured facts: **the wall-clock gain depends on the design being
instruction-bound** (Ibex CoreMark loses ~11% of its instructions but its
wall time does not move — its host bottleneck is memory), and **BOLT on top
of a PGO build is net negative**; PGO alone wins.

## Native compilation

`cargo build --release --features jit` adds the in-process JIT and the AOT
backend. They are switched on at run time; see the
[user guide](user-guide.md#native-compilation) for when they pay.

## Repository layout

This fork holds both halves of xezim: the simulator with the command-line tool,
and the shared front end from [xezim-core](https://github.com/aionhw/xezim-core):

```
xezim-core/                 — preprocessor, parser, elaboration, values, SDF, VCD
src/                        — bytecode compiler, simulator, CLI (binary: xezim)
```

```
.
├── src/
│   ├── main.rs, cli_compat.rs   — command line, including other simulators' spellings
│   ├── lib.rs                   — library API: parse, elaborate, simulate
│   └── compiler/
│       ├── bytecode.rs          — bytecode compiler for processes and continuous assigns
│       ├── simulator.rs         — event-driven kernel and bytecode executors
│       ├── simulator/           — VPI, code coverage, constraint solving, timing checks, names
│       ├── jit.rs, aot.rs       — native compilation (feature `jit`)
│       └── fst_sink.rs          — FST waveform writer
├── include/                     — svdpi.h, vpi_user.h, sv_vpi_user.h, the UVM DPI driver
├── contrib/cocotb/              — cocotb runner backend and its pytest suite
├── docs/                        — user guide and topic guides
├── scripts/                     — PGO build, UVM DPI build, local-core switch
└── tests/                       — integration test suites (see CONTRIBUTING.md)
```

## Working on xezim-core

In this fork the front end is the directory `xezim-core/`, a path dependency.
Edit it there; `cargo build` picks the change up. See `FORK.md` for the
upstream revision it came from and how to take a newer one.
