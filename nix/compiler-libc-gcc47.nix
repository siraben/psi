# Release 14.12 of nixpkgs skipped GCC 4.7. Only install the C driver,
# front end and runtime; use the matrix target's headers and binutils.
{
  stdenvNoCC,
  fetchurl,
  upx,
  patchelf,
  glibc,
}:
stdenvNoCC.mkDerivation {
  pname = "gcc";
  version = "4.7.4";
  src = fetchurl {
    url = "https://s3.amazonaws.com/compiler-explorer/opt/gcc-4.7.4.tar.xz";
    hash = "sha256-EEMpLpyC2+2fucCroYxCXgt6GacHpyG4XehNRNVuAZc=";
  };
  nativeBuildInputs = [
    upx
    patchelf
  ];
  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;
  installPhase = ''
    sub=gcc/x86_64-linux-gnu/4.7.4
    mkdir -p "$out/bin" "$out/libexec/$sub" "$out/lib/$sub"
    cp bin/gcc "$out/bin/"
    cp libexec/$sub/{cc1,collect2} "$out/libexec/$sub/"
    cp -r lib/$sub/{*.o,*.a,include} "$out/lib/$sub/"
    mkdir "$out/lib64"
    cp -P lib64/libgcc_s.so* "$out/lib64/"
    mkdir "$out/lib/$sub/include-fixed"
    cp lib/$sub/include-fixed/{limits,syslimits}.h "$out/lib/$sub/include-fixed/"
    for exe in "$out/bin/gcc" "$out/libexec/$sub/"*; do
      upx -d "$exe"
      patchelf --set-interpreter '${glibc}/lib/ld-linux-x86-64.so.2' "$exe"
    done
    cp -P libexec/$sub/liblto_plugin.so* "$out/libexec/$sub/"
  '';
  passthru.isGNU = true;
}
