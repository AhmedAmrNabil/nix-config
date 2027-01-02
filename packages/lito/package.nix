{
  lib,
  stdenv,
  stdenvNoCC,
  makeSetupHook,
  writableTmpDirAsHomeHook,
  fetchFromGitHub,
  nix-update-script,
  cmake,
  ninja,
  pkg-config,
  llvmPackages_22,
  lua5_5,
  zstd,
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
llvmPackages_22.libcxxStdenv.mkDerivation (finalAttrs: {
  pname = "lito";
  version = "0.8.24";

  src = fetchFromGitHub {
    owner = "litocpp";
    repo = "lito";
    tag = "v${finalAttrs.version}";
    hash = "sha256-Erfpb5AxD7It16QAwLVtw5Sw5BifpXz/NkyC3TvT/XQ=";
  };

  patches = [
    ./nix-support.patch
  ];

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
    llvmPackages_22.bintools
    (llvmPackages_22.clang-tools.override { enableLibcxx = true; })
  ];

  buildInputs = [
    lua5_5
    zstd
  ];

  cmakeFlags = [
    (lib.cmakeBool "CMAKE_INTERPROCEDURAL_OPTIMIZATION" false)
    (lib.cmakeBool "LITO_USE_SYSTEM_ZSTD" true)
    (lib.cmakeBool "BUILD_TESTING" finalAttrs.finalPackage.doCheck)
    (lib.cmakeBool "FETCHCONTENT_FULLY_DISCONNECTED" true)
  ]
  ++ lib.mapAttrsToList (
    name: dep:
    lib.cmakeFeature "FETCHCONTENT_SOURCE_DIR_${lib.toUpper name}" "${fetchFromGitHub {
      inherit (dep) owner repo rev;
      hash = dep.narHash;
    }}"
  ) (lib.importJSON "${finalAttrs.src}/deps.json");

  cmakeBuildType = "Release";

  hardeningDisable = [ "fortify" ];

  env.NIX_CFLAGS_COMPILE = "-Wno-unused-command-line-argument";

  passthru = {
    updateScript = nix-update-script { };

    configHook = makeSetupHook {
      name = "lito-config-hook";
      propagatedBuildInputs = [
        finalAttrs.finalPackage
        writableTmpDirAsHomeHook
        git
        llvmPackages_22.lld
        llvmPackages_22.llvm
      ];
      substitutions = {
        clangUnwrapped = "${llvmPackages_22.clang-unwrapped}";
        llvmConfig = lib.getExe' (lib.getDev llvmPackages_22.llvm) "llvm-config";
        clangIncludeDir = "${lib.getDev llvmPackages_22.libclang}/include";
        clangCmakeDir = "${lib.getDev llvmPackages_22.libclang}/lib/cmake";
        clangCppLib = "${lib.getLib llvmPackages_22.libclang}/lib/libclang-cpp.so";
        gcc = "${stdenv.cc.cc}";
        gccLib = "${lib.getLib stdenv.cc.cc}";
        gccVersion = stdenv.cc.cc.version;
      };
    } ./lito-config-hook.sh;

    buildHook = makeSetupHook {
      name = "lito-build-hook";
      propagatedBuildInputs = [
        finalAttrs.finalPackage.configHook
      ];
    } ./lito-build-hook.sh;

    installHook = makeSetupHook {
      name = "lito-install-hook";
      propagatedBuildInputs = [
        finalAttrs.finalPackage.configHook
      ];
    } ./lito-install-hook.sh;

    fetchDeps =
      {
        pname,
        version ? null,
        name ? "${pname}${lib.optionalString (version != null) "-${version}"}-lito-deps",
        src,
        hash,
        sourceRoot ? null,
        patches ? [ ],
        postPatch ? "",
        preFetch ? "",
        fetchFlags ? [ ],
        withCargo ? false,
        extraNativeBuildInputs ? [ ],
      }:
      stdenvNoCC.mkDerivation {
        inherit
          name
          src
          sourceRoot
          patches
          postPatch
          ;

        nativeBuildInputs = [
          finalAttrs.finalPackage
          writableTmpDirAsHomeHook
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

          export XDG_DATA_HOME="$HOME/.local/share"
          export XDG_CACHE_HOME="$HOME/.cache"
          export CARGO_HOME="$HOME/.cargo"
          export SSL_CERT_FILE="${cacert}/etc/ssl/certs/ca-bundle.crt"
          export GIT_SSL_CAINFO="$SSL_CERT_FILE"
          mkdir -p "$XDG_DATA_HOME" "$XDG_CACHE_HOME" "$CARGO_HOME"

          ${preFetch}

          lito fetch --no-config --locked --output "$TMPDIR/source-bundle" ${lib.escapeShellArgs fetchFlags}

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
      };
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
