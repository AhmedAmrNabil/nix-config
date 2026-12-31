{
  lib,
  stdenv,
  stdenvNoCC,
  runCommand,
  fetchFromGitHub,
  fetchzip,
  cmake,
  ninja,
  pkg-config,
  llvmPackages_22,
  zstd,
  openssl,
  git,
  curl,
  cacert,
  gnutar,
  xz,
  gzip,
  bzip2,
  cargo,
  rustc,
}:

let
  rstdSrc = fetchFromGitHub {
    owner = "litocpp";
    repo = "rstd";
    rev = "28a4be1dba939dbf830ff2b3628770d81a5ac5e5";
    hash = "sha256-z8MKP6Xo0tVwBDOQAfaJCFy+a9iJJHOvNLqI+Q6Xd4Q=";
  };
  ligraphSrc = fetchFromGitHub {
    owner = "litocpp";
    repo = "ligraph";
    rev = "9df4a627d4286a91ef21d0316af96e65926b76d1";
    hash = "sha256-0quA8uQ7KIddQWaCwFRtm6FjZo3ZEq6M66F4HGlbGn0=";
  };
  luatoSrc = fetchFromGitHub {
    owner = "litocpp";
    repo = "luato";
    rev = "ff2f2cd4a39848b730e9dce6916f0dbbf632784b";
    hash = "sha256-nbHbsK/fbYtdz3WxmksgYVh69WVwsDpakvqrVuHlCaI=";
  };
  licryptoSrc = fetchFromGitHub {
    owner = "litocpp";
    repo = "licrypto";
    rev = "dc7c686a3659b5708abe38b4b682a3108fd887c6";
    hash = "sha256-jq+J96Dl+tklbx71O+2wpOiYHOTEGkYKfmoqD7fTnW0=";
  };
  lirestoSrc = fetchFromGitHub {
    owner = "litocpp";
    repo = "liresto";
    rev = "f5edd2cd78f5efccee9ff68b0e89197cc8269d3c";
    hash = "sha256-2hx9bhk0Ogkkz2lgHUSK+yMNhVJCMx2DvBk8ql20SzU=";
  };
  zstdSrc = fetchFromGitHub {
    owner = "facebook";
    repo = "zstd";
    rev = "f8745da6ff1ad1e7bab384bd1f9d742439278e99";
    hash = "sha256-tNFWIT9ydfozB8dWcmTMuZLCQmQudTFJIkSr0aG7S44=";
  };
  luaSrc = fetchzip {
    url = "https://www.lua.org/ftp/lua-5.5.1.tar.gz";
    hash = "sha256-vb3Nt5dMPL/G6L1MmJPGQnQT3F8p6iK6Gu2F/cG00ho=";
  };
in
llvmPackages_22.libcxxStdenv.mkDerivation (finalAttrs: {
  pname = "lito";
  version = "0.8.23";

  src = fetchFromGitHub {
    owner = "litocpp";
    repo = "lito";
    tag = "v${finalAttrs.version}";
    hash = "sha256-tN1Lfohg/KZkBmC2uo8Y7X89Zqqeuzoj49Jl5ygAb8s=";
  };

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
    llvmPackages_22.bintools
    (llvmPackages_22.clang-tools.override { enableLibcxx = true; })
  ];

  buildInputs = [
    zstd
    openssl
  ];

  cmakeFlags = [
    (lib.cmakeBool "FETCHCONTENT_FULLY_DISCONNECTED" true)
    (lib.cmakeFeature "FETCHCONTENT_SOURCE_DIR_RSTD" "${rstdSrc}")
    (lib.cmakeFeature "FETCHCONTENT_SOURCE_DIR_LIGRAPH" "${ligraphSrc}")
    (lib.cmakeFeature "FETCHCONTENT_SOURCE_DIR_LUATO" "${luatoSrc}")
    (lib.cmakeFeature "FETCHCONTENT_SOURCE_DIR_LICRYPTO" "${licryptoSrc}")
    (lib.cmakeFeature "FETCHCONTENT_SOURCE_DIR_LIRESTO" "${lirestoSrc}")
    (lib.cmakeFeature "FETCHCONTENT_SOURCE_DIR_ZSTD" "${zstdSrc}")
    (lib.cmakeFeature "FETCHCONTENT_SOURCE_DIR_LUA" "${luaSrc}")
  ];

  hardeningDisable = [ "fortify" ];

  cmakeBuildType = "Release";
  doCheck = false;

  passthru = {
    # Lito validates that Clang plugin SDK artifacts (llvm-config, headers,
    # ClangConfig.cmake, libclang-cpp) canonicalize inside the compiler's prefix,
    # and expects Clang to locate libstdc++.modules.json and <strstream>.
    llvmSdk = runCommand "lito-llvm-sdk-${llvmPackages_22.clang.version}" { } ''
      mkdir -p "$out/bin" "$out/include" "$out/lib/cmake"

      cat > "$out/bin/clang" <<'EOF'
      #!${llvmPackages_22.stdenv.shell}
      exec ${llvmPackages_22.clang}/bin/clang "$@"
      EOF
      cat > "$out/bin/clang++" <<'EOF'
      #!${llvmPackages_22.stdenv.shell}
      exec ${llvmPackages_22.clang}/bin/clang++ \
        -B${stdenv.cc.cc}/lib \
        -B${stdenv.cc.cc.lib}/lib \
        -isystem ${stdenv.cc.cc}/include/c++/${stdenv.cc.cc.version}/backward \
        "$@"
      EOF
      cat > "$out/bin/llvm-config" <<EOF
      #!${llvmPackages_22.stdenv.shell}
      result=\$(${llvmPackages_22.llvm.dev}/bin/llvm-config "\$@") || exit \$?
      printf '%s\n' "\$result" | sed "s|${llvmPackages_22.llvm.dev}/include|$out/include|g"
      EOF
      cat > "$out/bin/clang-scan-deps" <<'EOF'
      #!${llvmPackages_22.stdenv.shell}
      exec ${llvmPackages_22.clang-unwrapped}/bin/clang-scan-deps "$@"
      EOF
      cat > "$out/bin/clang-format" <<'EOF'
      #!${llvmPackages_22.stdenv.shell}
      exec ${llvmPackages_22.clang-unwrapped}/bin/clang-format "$@"
      EOF
      cat > "$out/bin/llvm-ar" <<'EOF'
      #!${llvmPackages_22.stdenv.shell}
      exec ${llvmPackages_22.llvm}/bin/llvm-ar "$@"
      EOF
      cat > "$out/bin/llvm-strip" <<'EOF'
      #!${llvmPackages_22.stdenv.shell}
      exec ${llvmPackages_22.llvm}/bin/llvm-strip "$@"
      EOF
      cat > "$out/bin/llvm-objcopy" <<'EOF'
      #!${llvmPackages_22.stdenv.shell}
      exec ${llvmPackages_22.llvm}/bin/llvm-objcopy "$@"
      EOF
      cat > "$out/bin/ld.lld" <<'EOF'
      #!${llvmPackages_22.stdenv.shell}
      exec ${llvmPackages_22.lld}/bin/ld.lld "$@"
      EOF
      chmod +x "$out/bin/"*

      cp -r --no-preserve=mode ${llvmPackages_22.llvm.dev}/include/* "$out/include/"
      cp -r --no-preserve=mode ${llvmPackages_22.libclang.dev}/include/* "$out/include/"
      cp -r --no-preserve=mode ${llvmPackages_22.llvm.dev}/lib/cmake/llvm "$out/lib/cmake/"
      cp -r --no-preserve=mode ${llvmPackages_22.libclang.dev}/lib/cmake/clang "$out/lib/cmake/"
      cp -a ${llvmPackages_22.libclang.lib}/lib/libclang-cpp.so* "$out/lib/"
    '';

    fetchDeps =
      {
        pname,
        version ? null,
        name ? "${pname}${lib.optionalString (version != null) "-${version}"}-lito-deps",
        src,
        hash,
        sourceRoot ? null,
        preFetch ? "",
        fetchFlags ? [ ],
        withCargo ? false,
        extraNativeBuildInputs ? [ ],
        ...
      }@args:
      stdenvNoCC.mkDerivation (
        (builtins.removeAttrs args [
          "pname"
          "version"
          "name"
          "hash"
          "preFetch"
          "fetchFlags"
          "withCargo"
          "extraNativeBuildInputs"
        ])
        // {
          inherit name src;
          inherit sourceRoot;

          nativeBuildInputs = [
            finalAttrs.finalPackage
            llvmPackages_22.clang-unwrapped
            git
            curl
            cacert
            gnutar
            xz
            gzip
            bzip2
            zstd
          ]
          ++ lib.optionals withCargo [
            cargo
            rustc
          ]
          ++ extraNativeBuildInputs;

          outputHashAlgo = null;
          outputHash = hash;
          outputHashMode = "recursive";

          dontConfigure = true;
          dontInstall = true;
          dontFixup = true;

          buildPhase = ''
            runHook preBuild

            export HOME="$TMPDIR/home"
            export XDG_DATA_HOME="$TMPDIR/xdg-data"
            export XDG_CACHE_HOME="$TMPDIR/xdg-cache"
            export CARGO_HOME="$TMPDIR/cargo-home"
            export SSL_CERT_FILE="${cacert}/etc/ssl/certs/ca-bundle.crt"
            export GIT_SSL_CAINFO="$SSL_CERT_FILE"
            mkdir -p "$HOME" "$XDG_DATA_HOME" "$XDG_CACHE_HOME" "$CARGO_HOME"

            ${preFetch}

            if [ -f lito.lock ]; then
              cp lito.lock "$TMPDIR/lito.lock.orig"
            fi

            # Note: `lito fetch --locked --output` currently fails in lito 0.8.23 because
            # `--locked` skips populating the HTTP registry index cache that `write_source_bundle`
            # expects. Running without `--locked` still honors all pinned versions in `lito.lock`,
            # and we assert below that `lito.lock` was not modified.
            lito fetch --no-config --output "$TMPDIR/source-bundle" ${lib.escapeShellArgs fetchFlags}

            if [ -f "$TMPDIR/lito.lock.orig" ] && ! cmp -s "$TMPDIR/lito.lock.orig" lito.lock; then
              echo "error: lito fetch modified lito.lock" >&2
              diff -u "$TMPDIR/lito.lock.orig" lito.lock >&2 || true
              exit 1
            fi

            # Remove live registry index snapshots (which include volatile ETags and future
            # upstream releases). Offline `--frozen` builds resolve strictly from `lito.lock`
            # and only read `v1/registry/source/*`.
            rm -rf "$TMPDIR/source-bundle/v1/registry/index"

            # Normalize Git source bundle checkouts so the FOD output is bit-for-bit reproducible.
            # Lito only invokes `git -C <dir> rev-parse --verify HEAD` when reading Git entries
            # from a source bundle, so a minimal stub .git directory is sufficient and avoids
            # non-deterministic packfiles, timestamps, index metadata, and local cache paths.
            if [ -d "$TMPDIR/source-bundle/v1/git" ]; then
              for dir in "$TMPDIR/source-bundle/v1/git"/*; do
                [ -d "$dir/.git" ] || continue
                commit=$(git -C "$dir" rev-parse --verify HEAD)
                rm -rf "$dir/.git"
                mkdir -p "$dir/.git/objects" "$dir/.git/refs"
                printf '%s\n' "$commit" > "$dir/.git/HEAD"
              done
            fi

            mv "$TMPDIR/source-bundle" "$out"

            runHook postBuild
          '';
        }
      );
  };

  meta = with lib; {
    description = "Module-first C++ build tool with manifest";
    homepage = "https://github.com/litocpp/lito";
    license = [
      licenses.mit
      licenses.asl20
    ];
    platforms = platforms.unix;
    mainProgram = "lito";
  };
})
