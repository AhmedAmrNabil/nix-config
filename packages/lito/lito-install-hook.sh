# shellcheck shell=bash

litoInstallPhase() {
    runHook preInstall

    if [ -z "${_LITO_CONFIG_DONE:-}" ]; then
        litoConfigHook
    fi

    if [ -n "${_LITO_BUILD_DONE:-}" ]; then
        local flags=()
        if [ -n "${LITO_SOURCE_BUNDLE:-}" ]; then
            flags+=(--source-bundle "$LITO_SOURCE_BUNDLE")
        fi
        concatTo flags litoFlags litoInstallFlags

        LD_LIBRARY_PATH="${LITO_HOST_LD_LIBRARY_PATH:-}${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
            lito install \
            --no-config \
            --profile "${litoProfile:-release}" \
            --prefix "$out" \
            --no-build \
            "${flags[@]}"
    else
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
            --prefix "$out" \
            -j "$NIX_BUILD_CORES" \
            "${flags[@]}"
    fi

    runHook postInstall
}

if [ -z "${dontUseLitoInstall-}" ] && { [ -z "${installPhase-}" ] || [ "${installPhase-}" = "ninjaInstallPhase" ]; }; then
    installPhase=litoInstallPhase
fi
