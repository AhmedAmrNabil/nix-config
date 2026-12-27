{
  lib,
  buildDotnetModule,
  fetchFromGitHub,
  dotnetCorePackages,
}:

buildDotnetModule (finalAttrs: {
  pname = "artemis-rgb-plugins";
  version = "1.2026.1204.1";

  src = fetchFromGitHub {
    owner = "Artemis-RGB";
    repo = "Artemis.Plugins";
    rev = "c5bf27424ab7858c333d7c3e211890be90f66813";
    hash = "sha256-Q1PJkf0L0hpR5KcpgzRPrCcFAH/KweqOQPOxUgcQrBs=";
  };

  strictDeps = true;
  __structuredAttrs = true;

  dotnet-sdk = dotnetCorePackages.sdk_10_0;
  dotnet-runtime = dotnetCorePackages.runtime_10_0;

  env.DOTNET_ROLL_FORWARD = "Major";

  # All Linux-compatible plugins from Artemis.Plugins
  projectFile = [
    "src/Collections/Artemis.Plugins.Input/Artemis.Plugins.Input.csproj"
    "src/Collections/Artemis.Plugins.PhilipsHue/Artemis.Plugins.PhilipsHue.csproj"
    "src/Collections/Artemis.Plugins.WebAPI/Artemis.Plugins.WebAPI.csproj"
    "src/Devices/Artemis.Plugins.Devices.Debug/Artemis.Plugins.Devices.Debug.csproj"
    "src/Devices/Artemis.Plugins.Devices.DMX/Artemis.Plugins.Devices.DMX.csproj"
    "src/Devices/Artemis.Plugins.Devices.OpenRGB/Artemis.Plugins.Devices.OpenRGB.csproj"
    "src/Devices/Artemis.Plugins.Devices.PicoPi/Artemis.Plugins.Devices.PicoPi.csproj"
    "src/Devices/Artemis.Plugins.Devices.Wooting/Artemis.Plugins.Devices.Wooting.csproj"
    "src/Devices/Artemis.Plugins.Devices.WS281X/Artemis.Plugins.Devices.WS281X.csproj"
    "src/LayerBrushes/Artemis.Plugins.LayerBrushes.Ambilight/Artemis.Plugins.LayerBrushes.Ambilight.csproj"
    "src/LayerBrushes/Artemis.Plugins.LayerBrushes.Color/Artemis.Plugins.LayerBrushes.Color.csproj"
    "src/LayerBrushes/Artemis.Plugins.LayerBrushes.Noise/Artemis.Plugins.LayerBrushes.Noise.csproj"
    "src/LayerBrushes/Artemis.Plugins.LayerBrushes.Particle/Artemis.Plugins.LayerBrushes.Particle.csproj"
    "src/LayerBrushes/Artemis.Plugins.LayerBrushes.RemoteControl/Artemis.Plugins.LayerBrushes.RemoteControl.csproj"
    "src/LayerEffects/Artemis.Plugins.LayerEffects.Filter/Artemis.Plugins.LayerEffects.Filter.csproj"
    "src/LayerEffects/Artemis.Plugins.LayerEffects.LedReveal/Artemis.Plugins.LayerEffects.LedReveal.csproj"
    "src/LayerEffects/Artemis.Plugins.LayerEffect.Strobe/Artemis.Plugins.LayerEffect.Strobe.csproj"
    "src/Modules/Artemis.Plugins.Modules.DefaultProfile/Artemis.Plugins.Modules.DefaultProfile.csproj"
    "src/Modules/Artemis.Plugins.Modules.Profiles/Artemis.Plugins.Modules.Profiles.csproj"
    "src/Modules/Artemis.Plugins.Modules.TestData/Artemis.Plugins.Modules.TestData.csproj"
    "src/Modules/Artemis.Plugins.Modules.Time/Artemis.Plugins.Modules.Time.csproj"
    "src/Nodes/Artemis.Plugins.Nodes.General/Artemis.Plugins.Nodes.General.csproj"
    "src/Other/Artemis.Plugins.Profiling/Artemis.Plugins.Profiling.csproj"
  ];

  nugetDeps = ./plugins-deps.json;
  useAppHost = false;
  executables = [ ];

  postPatch = ''
    # These Linux-compatible plugins declare net10.0-windows even though they don't use WPF/WinForms.
    for proj in \
      src/Devices/Artemis.Plugins.Devices.Wooting/Artemis.Plugins.Devices.Wooting.csproj \
      src/LayerBrushes/Artemis.Plugins.LayerBrushes.Ambilight/Artemis.Plugins.LayerBrushes.Ambilight.csproj \
      src/LayerBrushes/Artemis.Plugins.LayerBrushes.Color/Artemis.Plugins.LayerBrushes.Color.csproj \
      src/LayerBrushes/Artemis.Plugins.LayerBrushes.Noise/Artemis.Plugins.LayerBrushes.Noise.csproj \
      src/LayerBrushes/Artemis.Plugins.LayerBrushes.RemoteControl/Artemis.Plugins.LayerBrushes.RemoteControl.csproj; do
      substituteInPlace "$proj" \
        --replace-fail '<TargetFramework>net10.0-windows</TargetFramework>' \
                       '<TargetFramework>net10.0</TargetFramework>'
    done
  '';

  installPhase = ''
    runHook preInstall

    for proj in "''${dotnetProjectFiles[@]}"; do
      name="$(basename "$proj" .csproj)"
      dotnet publish "$proj" \
        -maxcpucount:"$NIX_BUILD_CORES" \
        -p:ContinuousIntegrationBuild=true \
        -p:Deterministic=true \
        -p:OverwriteReadOnlyFiles=true \
        --output "$out/lib/artemis-rgb/Plugins/$name" \
        --configuration "$dotnetBuildType" \
        --no-restore \
        --no-build \
        --runtime linux-x64 \
        --no-self-contained \
        -p:PublishTrimmed=false
    done

    runHook postInstall
  '';

  meta = {
    description = "Official Linux-compatible plugins for Artemis RGB";
    homepage = "https://github.com/Artemis-RGB/Artemis.Plugins";
    license = {
      fullName = "PolyForm Noncommercial License 1.0.0";
      shortName = "polyform-noncommercial-1.0.0";
      url = "https://polyformproject.org/licenses/noncommercial/1.0.0";
      free = false;
    };
    maintainers = with lib.maintainers; [ AhmedAmr ];
    platforms = [ "x86_64-linux" ];
  };
})
