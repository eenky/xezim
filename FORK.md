# The xez fork of Xezim

Our own line of [Xezim](https://github.com/aionhw/xezim) (Apache-2.0), so that
our testbenches do not wait for upstream releases. Work happens on the branch
`xez`; `main` stays as GitHub forked it.

The version is the upstream one plus `+xez.N`: `xezim --version`.

## What is different

| Problem | Where it showed | Test |
|---|---|---|
| `$cast(t, item)` returned 0 when a class shares the name of the variable `t` | register-model adapters: every register read failed | `cast_variable_named_like_class`, `uvm_register_model` |
| An object made after a method returned a virtual interface was lost | `create` after `uvm_config_db#(virtual ...)::get` gave null | `virtual_interface_return_then_new` |
| `C#(T)::handle = new` from outside the class left the handle null | parameterized singletons | `new_into_static_specialization` |
| A delay in a package rounded to the precision of the module that ran it | bus timing written in `ps` in a package lasted whole nanoseconds | `package_delay_precision` |
| A process waiting at `@(...)` missed an edge made late in a time step by a fork child, `#0` or a resumed `wait` | a checker with a delay in its `always` reported nothing | `late_edge_waiters` |
| `{first, depth} = v` gave properties the wrong bits when any class has functions with those names | coverage counted too often | `concat_into_properties` |
| `randomize()` failed, or never picked a `dist` item, if a constraint reads an ordinary array at a random index | a step placed before a stored time | `constraint_state_element` |
| `randomize()` overwrote ordinary arrays, or arrays switched off with `rand_mode(0)` or `randomize(x)`, in an `==` constraint | found while fixing the line above | `constraint_state_unchanged` |
| `randomize()` sometimes gave up on a constraint set that has solutions | an upstream test failed when the random values changed | `constraint_counts` |
| Code added to one module changed the random values of another | a seed stopped reproducing its failure | `random_stability` |
| A `for` loop without a condition did not wait at `@`, `#` or `wait` in its body | an SPI agent hung at the first clock edge | `endless_for_waits` |
| The coverage file left out automatic bins and bins never hit, and its order changed | every bin had to be named by hand | `every_covergroup_bin_is_listed` |

`new` into array elements and string queues inside maps were broken in 0.11.7
and are fixed upstream in 0.11.8; `new_into_elements` keeps them fixed here.

`xezim-core`, a second repository upstream, is the directory `xezim-core/`
here, so that a fix in both halves is one commit.

The CI runs on Linux only: upstream's macOS job is removed, because we do not use
macOS. Leave it out when a sync brings it back.

## Build

```bash
scripts/install-xez.sh            # release build into ~/.local/xez/bin/xezim
```

With 8 GB of memory or less, `XEZ_LOW_MEMORY=1` uses less at some cost in speed.

## Fix a problem

1. Cut it down to a design that prints `PASS` or `FAIL`, and check it against
   the LRM: the testbench may be wrong.
2. Put the design in `tests/fixtures/xez/` and its test in
   `tests/classes/xez_problems.rs`.
3. Fix it, note it in `NOTES.md` with `Fork:` and in the table above, and raise
   `+xez.N` in `Cargo.toml`, `xezim-core/Cargo.toml` and
   `xezim-core/xezim-parser/Cargo.toml`, which must agree.
4. `cargo test --release --test classes xez_problems`, then our testbenches.

## Take a newer upstream

```bash
scripts/sync-upstream.sh --check  # how far behind are we?
scripts/sync-upstream.sh          # merge xezim and its core; pushes nothing
```

`fork/upstream.env` records the two upstream revisions. When upstream fixes one
of our problems, keep our test and take their fix.
