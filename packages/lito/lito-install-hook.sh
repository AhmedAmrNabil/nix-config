# shellcheck shell=bash

litoInstallPhase() {
    runHook preInstall

    if [ -z "${_LITO_CONFIG_DONE:-}" ]; then
        litoConfigHook
    fi

    local flags=()
    if [ -n "${LITO_SOURCE_BUNDLE:-}" ]; then
        flags+=(--source-bundle "$LITO_SOURCE_BUNDLE")
    fi
    concatTo flags litoFlags litoInstallFlags

    LD_LIBRARY_PATH="${LITO_HOST_LD_LIBRARY_PATH:-}${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
        lito install \
        --no-config \
        --frozen \
        --use-env-flags \
        --profile "${litoProfile:-release}" \
        -c "toolchain.cc='${LITO_CC}'" \
        -c "toolchain.cxx='${LITO_CXX}'" \
        -c "toolchain.ar='${LITO_AR}'" \
        -c "toolchain.ld='${LITO_LD}'" \
        --prefix "$out" \
        -j "$NIX_BUILD_CORES" \
        "${flags[@]}"

    runHook postInstall
}

if [ -z "${dontUseLitoInstall-}" ] && { [ -z "${installPhase-}" ] || [ "${installPhase-}" = "ninjaInstallPhase" ]; }; then
    installPhase=litoInstallPhase
fi
