# shellcheck shell=bash

dontUseCmakeConfigure=1
dontUseNinjaBuild=1
dontUseNinjaInstall=1

if [ "${configurePhase-}" = "cmakeConfigurePhase" ]; then
    unset configurePhase
fi

_litoAddHostLibDir() {
    if [ -d "$1/lib" ]; then
        addToSearchPath LITO_HOST_LD_LIBRARY_PATH "$1/lib"
    fi
}

addEnvHooks "$hostOffset" _litoAddHostLibDir

litoConfigHook() {
    if [ -n "${_LITO_CONFIG_DONE:-}" ]; then
        return 0
    fi
    _LITO_CONFIG_DONE=1

    export XDG_DATA_HOME="$HOME/.local/share"
    export XDG_CACHE_HOME="$HOME/.cache"
    export CARGO_HOME="$HOME/.cargo"
    mkdir -p "$XDG_DATA_HOME" "$XDG_CACHE_HOME" "$CARGO_HOME"

    export LITO_CC="${LITO_CC:-@clang@}"
    export LITO_CXX="${LITO_CXX:-@clangxx@}"
    export LITO_AR="${LITO_AR:-@llvmAr@}"
    export LITO_LD="${LITO_LD:-@ldLld@}"
    export LITO_ALLOWED_ROOTS="${LITO_ALLOWED_ROOTS:-/nix/store}"
    export LITO_LLVM_CONFIG="@llvmConfig@"
    export LITO_LLVM_INCLUDE_DIR="@llvmIncludeDir@"
    export LITO_CLANG_INCLUDE_DIR="@clangIncludeDir@"
    export LITO_CLANG_CMAKE_DIR="@clangCmakeDir@"
    export LITO_CLANG_CPP_LIB="@clangCppLib@"
    export LIBCLANG_PATH="@libclangLib@"
    export LITO_STDLIB_MODULES_JSON="@gcc@/lib/libstdc++.modules.json"
    export LITO_STDLIB_LIBRARY="@gccLib@/lib/libstdc++.so"

    addToSearchPath LITO_HOST_LD_LIBRARY_PATH "@gccLib@/lib"
    addToSearchPath LITO_HOST_LD_LIBRARY_PATH "@libclangLib@"

    NIX_CFLAGS_COMPILE="${NIX_CFLAGS_COMPILE:+$NIX_CFLAGS_COMPILE }-isystem @gcc@/include/c++/@gccVersion@/backward"
    export NIX_CFLAGS_COMPILE

    addToSearchPath PATH "@clangUnwrapped@/bin"

    git config --global --add safe.directory '*'

    if [ -n "${litoDeps:-}" ]; then
        export LITO_SOURCE_BUNDLE="$NIX_BUILD_TOP/lito-source-bundle"
        mkdir -p "$LITO_SOURCE_BUNDLE/v1"
        for entry in "$litoDeps/v1"/*; do
            name=$(basename "$entry")
            case "$name" in
                # Copy `v1/git` out of /nix/store so compiled source locations do
                # not retain a runtime reference to the full `litoDeps` FOD.
                git) cp -r --no-preserve=mode "$entry" "$LITO_SOURCE_BUNDLE/v1/git" ;;
                *) ln -s "$entry" "$LITO_SOURCE_BUNDLE/v1/$name" ;;
            esac
        done
    fi
}

postConfigureHooks+=(litoConfigHook)
