# Evaluated by scripts/compiler-libc-cell; use the *source revision's* lock.
{
  root,
  rev,
  row,
  libc,
}:
let
  system = "x86_64-linux";
  f = builtins.getFlake ("git+file://" + root + "?rev=" + rev);
  p = import f.inputs.nixpkgs {
    inherit system;
    config.allowUnfree = true;
  };
  ps = p.pkgsStatic;
  m = ps.stdenv.cc.libc;
  old = commit: import (builtins.getFlake "github:NixOS/nixpkgs/${commit}") { inherit system; };
  legacy = old "4d2b37a84fad1091b9de401eb450aae66f1a741e"; # 22.11
  ancient = import (builtins.fetchTree {
    type = "github";
    owner = "NixOS";
    repo = "nixpkgs";
    rev = "6a3f5bcb061e1822f50e299f5616a0731636e4e7";
    narHash = "sha256-7X4jp9lLB0pDxIK/btVHnH9/+ET7uL9MtmWDoBU0acU=";
  }) { inherit system; }; # 18.09
  fil = f.inputs.filnix.legacyPackages.${system}.pkgsFilc;
  native =
    if row == "gcc46" then
      p.minimal-bootstrap.gcc46
    else if row == "gcc47" then
      p.callPackage ./compiler-libc-gcc47.nix { }
    else if row == "gcc5" then
      ancient.gcc5.cc // { meta.platforms = [ system ]; }
    else if
      builtins.elem row [
        "gcc48"
        "gcc49"
        "gcc6"
        "gcc7"
        "gcc8"
        "gcc9"
        "gcc10"
        "gcc11"
        "gcc12"
      ]
    then
      legacy.${row}.cc
    else
      p.${row}.cc;
  gnu = libc == "glibc";
  packages = f.packages.${system};
  base =
    if libc == "musl" then
      packages.psi-static
    else if gnu then
      packages.${
        if
          builtins.elem row [
            "gcc46"
            "clang"
            "compcert"
            "tcc"
          ]
        then
          "psi-${row}"
        else if
          builtins.elem row [
            "gcc47"
            "gcc48"
            "gcc49"
            "gcc5"
          ]
        then
          "psi-gcc46"
        else
          "psi-gcc"
      }
    else if libc == "cosmo" then
      packages.psi-cosmocc
    else if row == "filc" && libc == "filc" then
      packages.psi-filc
    else
      throw "not a paired target";
  crossCC = "${ps.stdenv.cc}/bin/${ps.stdenv.cc.targetPrefix}cc";
  gccMusl = p.writeShellScript "${row}-musl" ''
    exec ${native}/bin/gcc -specs=${m.dev}/lib/musl-gcc.specs "$@"
  '';
  # CompCert performs its own C compilation, but delegates cpp, as and ld.
  config = p.runCommand "ccomp-musl.ini" { } ''
    sed -e 's|^stdlib_path=.*|stdlib_path=${p.compcert}/lib/compcert|' \
      -e 's@^\(prepro\|asm\|linker\)=.*@\1=${crossCC}@' ${p.compcert}/share/compcert.ini > "$out"
  '';
  cosmo = (import f.inputs.nixpkgs-cosmo { inherit system; }).cosmocc;
  # -mclang compiles both halves; the single-arch linker consumes only the
  # x86_64 objects. Don't pass the gcc-only -fportcosmo flag to Clang.
  cosmoClangKit =
    if row == "cosmoclang" then
      cosmo
    else
      p.runCommand "cosmocc-with-stock-clang" { } ''
        mkdir -p "$out/libexec" "$out/bin"
        ln -s ${cosmo}/include "$out/"
        ln -s ${cosmo}/bin/* "$out/bin/"
        ln -s ${p.clang.cc}/bin/clang "$out/libexec/clang"
      '';
  clangCosmo = p.writeShellScript "${row}-cosmo" ''
    if [[ $1 == --version ]]; then exec ${cosmoClangKit}/libexec/clang --version; fi
    for a in "$@"; do
      if [[ $a == -c ]]; then exec ${cosmoClangKit}/bin/cosmocc -mclang "$@"; fi
    done
    exec ${cosmo}/bin/x86_64-unknown-cosmo-cc "$@"
  '';
  # Old fixincludes trees can contain pthread.h from the compiler's build
  # libc. Reuse only GCC's own limits wrapper, not those system headers.
  gccLimits = p.runCommand "${row}-limits" { } ''
    dir=$(${native}/bin/gcc -print-file-name=include-fixed)
    mkdir "$out"
    for h in limits.h syslimits.h; do
      if test -e "$dir/$h"; then ln -s "$dir/$h" "$out/$h"; fi
    done
  '';
  cc =
    if libc == "musl" then
      if row == "compcert" then
        p.writeShellScript "ccomp-musl" ''exec ${p.compcert}/bin/ccomp -conf ${config} "$@"''
      else if row == "clang" then
        "${ps.buildPackages.clang}/bin/${ps.stdenv.cc.targetPrefix}clang"
      else if row == "tcc" then
        p.writeShellScript "tcc-musl" ''
          tcc=${p.tinycc.out}/bin/tcc
          args=(-nostdinc -isystem ${p.tinycc.lib}/lib/tcc/include -isystem ${m.dev}/include)
          for a in "$@"; do
            case "$a" in -v) exec "$tcc" -v;; -c|-E) exec "$tcc" "''${args[@]}" "$@";; esac
          done
          exec "$tcc" -vv "''${args[@]}" -nostdlib ${m}/lib/crt1.o ${m}/lib/crti.o \
            -L${m}/lib "$@" ${p.tinycc.lib}/lib/tcc/libtcc1.a ${m}/lib/libc.a "$(${crossCC} -print-libgcc-file-name)" ${m}/lib/crtn.o
        ''
      else if row == "gcc15" then
        crossCC
      else
        gccMusl
    else if
      libc == "cosmo"
      && builtins.elem row [
        "clang"
        "cosmoclang"
      ]
    then
      clangCosmo
    else if libc == "cosmo" && row != "cosmocc" then
      p.writeShellScript "${row}-cosmo" ''
        cc=${
          if row == "tcc" then
            "${p.tinycc.out}/bin/tcc"
          else if row == "compcert" then
            "${p.compcert}/bin/ccomp"
          else
            "${native}/bin/gcc"
        }
        case "$1" in -v|-version|--version) exec "$cc" "$1";; esac
        compile=0; obj=; previous=
        for a in "$@"; do
          if [[ $a == -c ]]; then compile=1; fi
          if [[ $previous == -o ]]; then obj=$a; fi
          previous=$a
        done
        if ((compile)); then
          "$cc" ${p.lib.optionalString (p.lib.hasPrefix "gcc" row) "-fno-pie -mno-red-zone -mno-tls-direct-seg-refs -fno-omit-frame-pointer"} \
            -nostdinc -isystem ${cosmo}/include -include libc/integral/normalize.inc -D__COSMOPOLITAN__ -D__COSMOCC__ "$@" || exit
          exec ${cosmo}/bin/fixupobj "$obj"
        fi
        exec ${cosmo}/bin/x86_64-unknown-cosmo-cc "$@"
      ''
    else if libc == "filc" then
      "${fil.stdenv.cc}/bin/cc"
    else if gnu && row == "clang" then
      "${p.clang}/bin/clang"
    else if
      gnu
      && builtins.elem row [
        "gcc48"
        "gcc49"
        "gcc5"
        "gcc6"
        "gcc7"
        "gcc8"
        "gcc9"
        "gcc10"
        "gcc11"
        "gcc12"
      ]
    then
      p.writeShellScript "${row}-gnu" ''
        cc=${p.wrapCC native}/bin/gcc
        exec "$cc" -nostdinc -isystem "$(${native}/bin/gcc -print-file-name=include)" \
          -isystem ${gccLimits} \
          -isystem ${p.glibc.dev}/include -B${p.glibc}/lib/ "$@"
      ''
    else if gnu && p.lib.hasPrefix "gcc" row && row != "gcc46" then
      "${p.wrapCC native}/bin/gcc"
    else
      null;
  altMusl = libc == "musl" && row != "gcc15";
in
base.overrideAttrs (prev: {
  hardeningDisable =
    if
      (altMusl && row == "compcert")
      ||
        p.lib.hasPrefix "gcc" row
        && !(builtins.elem row [
          "gcc13"
          "gcc14"
          "gcc15"
        ])
    then
      [ "all" ]
    else
      prev.hardeningDisable or [ ];
  pname = "psi-grid-${row}-${libc}";
  preBuild =
    (prev.preBuild or "")
    + p.lib.optionalString (cc != null) ''
      makeFlagsArray+=("CC=${cc}")
    ''
    + p.lib.optionalString (gnu && p.lib.hasPrefix "gcc" row && cc != null) ''
      ${cc} -H -E -include features.h -x c /dev/null >/dev/null
    ''
    + p.lib.optionalString altMusl ''
      makeFlagsArray+=("HARDENING=0" "LDFLAGS=-static ${if row == "tcc" then "" else "-Wl,-t"} ${
        p.lib.optionalString (row == "clang") "--unwindlib=none"
      } -L${ps.ncurses}/lib")
    ''
    +
      p.lib.optionalString
        (
          (altMusl || libc == "cosmo")
          && builtins.elem row [
            "tcc"
            "compcert"
          ]
        )
        ''
          makeFlagsArray+=("STRICT_CFLAGS=" "DEPFLAGS=")
        ''
    + ''
      for flag in $makeFlags "''${makeFlagsArray[@]}"; do
        case "$flag" in CC=*) driver="''${flag#CC=}";; esac
      done
      echo "matrix CC=$(command -v "$driver")"
      case "$driver" in *ccomp*|*compcert*) "$driver" -version;; *tcc*) "$driver" -v;; *) "$driver" --version;; esac
    '';
})
