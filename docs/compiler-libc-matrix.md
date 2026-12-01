# Psi compiler × libc build matrix

**Scope:** Psi `4e9376cb465aa1c21bbdce1e168d210ea1c460bc`, x86_64 Linux.
Built 2026-12-01 on `desktop` (NixOS, kernel 7.3.4, Nix 2.36.0+1). Rows identify the
compiler of **Psi's C translation units**, not the compiler used to build its
dependencies, the build-platform embed generator, assembler or linker. Each
GCC row tests **one release**, not every minor or patch release nearby.

| C compiler / paired driver | glibc 2.42-84 | musl 1.2.6 | Cosmopolitan (cosmocc 4.0.2) | Fil-C |
|---|---|---|---|---|
| GCC 4.6.4 | PASS | PASS | FAIL | N/A |
| GCC 4.7.4 | PASS | PASS | FAIL | N/A |
| GCC 4.8.5 | PASS | PASS | FAIL | N/A |
| GCC 4.9.4 | PASS | PASS | PASS | N/A |
| GCC 5.5.0 | PASS | PASS | PASS | N/A |
| GCC 6.5.0 | PASS | PASS | PASS | N/A |
| GCC 7.5.0 | PASS | PASS | PASS | N/A |
| GCC 8.5.0 | PASS | PASS | PASS | N/A |
| GCC 9.5.0 | PASS | PASS | PASS | N/A |
| GCC 10.4.0 | PASS | PASS | PASS | N/A |
| GCC 11.3.0 | PASS | PASS | PASS | N/A |
| GCC 12.2.0 | PASS | PASS | PASS | N/A |
| GCC 13.4.0 | PASS | PASS | PASS | N/A |
| GCC 14.4.0 | PASS | PASS | PASS | N/A |
| GCC 15.3.0 | PASS | PASS | PASS | N/A |
| Clang 21.1.8 | PASS | PASS | PASS | N/A |
| CompCert 3.17 | PASS | PASS | FAIL | N/A |
| TCC 0.9.27-unstable-2025-01-06 | PASS | PASS | FAIL | N/A |
| cosmocc / bundled GCC 14.1.0 | N/A | N/A | PASS | N/A |
| cosmocc `-mclang` / bundled Clang 19.1.0-rc3 | N/A | N/A | PASS | N/A |
| Fil-C 0.675 / patched Clang 20.1.8 | N/A | N/A | N/A | PASS |

**52 PASS, 5 FAIL, 0 BLOCKED, 27 N/A.** The [evidence manifest](compiler-libc-evidence.tsv)
records the Nix derivation for each of the 57 attempted cells, plus either the
SHA-256 of the tested ELF or a diagnostic from the failed build.

**PASS** means the target driver compiled the Psi sources, linked the executable,
`psi --version` printed `0.4.0`, and `psi --eval 'return 6*7'` printed `42` on
this host. **FAIL** means a Psi compile or link attempt failed; it is not a
claim that a port is impossible. **BLOCKED** would mean a prerequisite stopped
the attempt. **N/A** denotes a paired ABI/driver, not a missing flake attribute:
Fil-C requires instrumented code and pointer metadata on both sides of its
library calls; cosmocc (including its Clang mode) is a Cosmopolitan driver,
not an alternative glibc or musl driver. Stock GCC and stock Clang are
tested separately. These are binary smoke tests, not the test suite, TLS
interoperability tests or cross-OS APE tests.

### What was built

- **glibc:** dynamically linked GNU/Linux executables; `readelf -l -d` shows the
  pinned glibc loader and `libc.so.6`. Historical GCC front ends are rewrapped
  with current binutils and libc. For old nixpkgs drivers with baked-in old
  glibc search paths we suppress default includes and explicitly select GCC's
  builtin headers and the current libc development tree. Legacy builds disable
  newer hardening flags unsupported by those compilers. The oldest builds use
  the flake's Lua 5.5 C89-number configuration (library **and** headers).
- **musl:** started with `psi-static`'s target libraries. Used the cross GCC
  driver or ran a specific GCC with musl's installed `musl-gcc.specs` (headers,
  crt and library search), the cross Clang driver without an unavailable unwind
  library, a CompCert configuration with **musl** cpp/as/link commands, or TCC
  with explicit musl includes, crt objects and `libc.a`. TCC also needs its own
  runtime and the target GCC builtins. Static ELF alone does not identify its
  libc: the non-default drivers trace archives at link time, and the default
  driver and package set target `x86_64-unknown-linux-musl`.
- **Cosmopolitan:** single-architecture static output and target-built archives
  from `psi-cosmocc` (including the kit's zlib headers). Stock GCC does **not**
  accept cosmocc's `-fportcosmo`; the stock rows compile with explicit kit
  includes, its predefined macros, no red zone, no direct TLS segment refs and
  `fixupobj`, then link with the kit's x86_64 driver, crt and libcosmo. Clang
  uses cosmocc's `-mclang` compilation path, selecting either the external
  Clang binary or the kit's own Clang, then the same single-arch link. Only
  the bundled GCC row claims the full patched GCC behavior. The Linux smoke
  does not establish portability of stock GCC output to other kernels.
  GCC 4.6–4.8 and CompCert fail to parse `_Atomic` in the kit's
  `libc/thread/thread.h:69`; TCC rejects `char16_t` in `libc/integral/c.inc:38`.
- **Fil-C:** explicitly used the filnix driver and `gnufilc0` libraries;
  `bin/psi` is a shell launcher. The actual `.psi-wrapped` ELF requests
  `ld-yolo-x86_64.so` and needs `libpizlo.so`, `libyolocimpl.so` and
  `libc.so.6666`. In contrast, in the initial flake build the unqualified `cc`
  picked host GCC and the link failed. The flake's unqualified `CC=cc` Clang
  experiment also picked GCC here; neither counts as a Clang-family pass.

### Reproduce / inspect

Run from this checkout with Nix flakes enabled. `GRID_REV` defaults to the
revision above; the runner evaluates that Git revision's flake and source, not
the working tree. The helper Nix files come from **this** checkout. Keep build
and smoke logs outside it:

```bash
export GRID_LOG_DIR=$(mktemp -d /tmp/psi-grid.XXXXXX)
scripts/compiler-libc-cell gcc46 musl
# All independent cells (do not stop on an expected FAIL):
for r in gcc46 gcc47 gcc48 gcc49 gcc{5..15} clang compcert tcc; do
  for c in glibc musl cosmo; do
    scripts/compiler-libc-cell "$r" "$c" || echo "inspect: $r-$c.log"
  done
done
scripts/compiler-libc-cell cosmocc cosmo
scripts/compiler-libc-cell cosmoclang cosmo
scripts/compiler-libc-cell filc filc
```

Each invocation uses `nix build -L --max-jobs 1 --cores 4 --no-link`.
`ROW-LIBC.out` identifies the immutable output; `ROW-LIBC.log` records Nix
diagnostics and the binary checks; the runner saves the successful derivation's
full build log as `ROW-LIBC.build`. `scripts/compiler-libc-cell --verify ROW LIBC`
rechecks a recorded output without starting a build. To recover
the compiler banner (`matrix CC=`), compile and link commands directly: `nix log "$(nix-store -q --deriver "$(cat "$GRID_LOG_DIR/gcc46-musl.out")")"`.
Build logs may not be available for substituted outputs on another machine;
`nix build --rebuild` on the same derivation requests a local rebuild.
Compiler sources are pinned in `flake.lock` and `nix/compiler-libc-cell.nix`:
GCC 4.6 is minimal-bootstrap; 4.7 is a hash-checked Compiler Explorer release
(unpacked and patched to run on NixOS); 5 uses nixpkgs 18.09; 4.8, 4.9 and
6–12 use 22.11. Only compiler executables/runtimes come from those old sets.

This run's local logs: `/tmp/psi-grid.FPdjFy/` (exploration and initial build
logs), `final/` underneath it (final recipe reruns).
