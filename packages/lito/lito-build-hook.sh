# shellcheck shell=bash

litoBuildPhase() {
    runHook preBuild

    if [ -z "${_LITO_CONFIG_DONE:-}" ]; then
        litoConfigHook
    fi

    local flags=()
    if [ -n "${LITO_SOURCE_BUNDLE:-}" ]; then
        flags+=(--source-bundle "$LITO_SOURCE_BUNDLE")
    fi
    concatTo flags litoFlags litoBuildFlags

    LD_LIBRARY_PATH="${LITO_HOST_LD_LIBRARY_PATH:-}${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
        lito build \
        --no-config \
        --frozen \
        --use-env-flags \
        --profile "${litoProfile:-release}" \
        -j "$NIX_BUILD_CORES" \
        "${flags[@]}"

    _LITO_BUILD_DONE=1

    runHook postBuild
}

if [ -z "${dontUseLitoBuild-}" ] && { [ -z "${buildPhase-}" ] || [ "${buildPhase-}" = "ninjaBuildPhase" ]; }; then
    buildPhase=litoBuildPhase
fi
