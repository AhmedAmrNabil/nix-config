{
  description = "Dev shell and Gradle build targets for an Android app";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/58ac2f0e900fb9d4929b18f4e4c5864aeabeb978";
    flake-parts.url = "github:hercules-ci/flake-parts/63bf28d1422cb81de4e64a29cb4c7b92ca5d97fc";
    flake-parts.inputs.nixpkgs-lib.follows = "nixpkgs";
  };

  outputs =
    inputs@{ flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [ "x86_64-linux" ];

      perSystem =
        {
          pkgs,
          system,
          lib,
          ...
        }:
        let
          # Match compileSdk and buildToolsVersion in app/build.gradle(.kts)
          platformVersions = [ "37" ];
          buildToolsVersions = [ "36.0.0" "37.0.0" ];
          aapt2BuildToolsVersion = builtins.head buildToolsVersions;

          androidSdk =
            (pkgs.androidenv.composeAndroidPackages {
              inherit platformVersions buildToolsVersions;
              includeEmulator = false;
              includeSources = false;
              includeSystemImages = false;
              includeNDK = false;
            }).androidsdk;

          jdk = pkgs.jdk21;
          javaHome = jdk.home;
          sdk = "${androidSdk}/libexec/android-sdk";
          aapt2 = "${sdk}/build-tools/${aapt2BuildToolsVersion}/aapt2";

          gradleTasks = {
            assembleDebug = ":app:assembleDebug";
            assembleRelease = ":app:assembleRelease";
            test = ":app:testDebugUnitTest";
            lint = ":app:lintDebug";
            build = "build";
            installDebug = ":app:installDebug";
          };

          mkGradleApp =
            name: task:
            let
              drv = pkgs.writeShellApplication {
                name = "gradle-${name}";
                runtimeInputs = [
                  jdk
                  androidSdk
                  pkgs.git
                ];
                text = ''
                  export ANDROID_HOME="${sdk}"
                  export ANDROID_SDK_ROOT="${sdk}"
                  export JAVA_HOME="${javaHome}"
                  if [ -f keystore/signing.env ]; then
                    # shellcheck disable=SC1091
                    source keystore/signing.env
                  fi
                  exec ./gradlew ${task} -Pandroid.aapt2FromMavenOverride=${aapt2} "$@"
                '';
              };
            in
            {
              type = "app";
              program = lib.getExe drv;
            };
        in
        {
          _module.args.pkgs = import inputs.nixpkgs {
            inherit system;
            config = {
              allowUnfree = true;
              android_sdk.accept_license = true;
            };
          };

          devShells.default = pkgs.mkShell {
            packages = [
              jdk
              androidSdk
              pkgs.git
              pkgs.unzip
              pkgs.jadx
            ];
            ANDROID_HOME = sdk;
            ANDROID_SDK_ROOT = sdk;
            JAVA_HOME = javaHome;
            GRADLE_OPTS = "-Dorg.gradle.project.android.aapt2FromMavenOverride=${aapt2}";
            shellHook = ''
              export PATH="$ANDROID_HOME/platform-tools:$PATH"
              if [ -f keystore/signing.env ]; then
                # shellcheck disable=SC1091
                source keystore/signing.env
              fi
            '';
          };

          apps = (lib.mapAttrs mkGradleApp gradleTasks) // {
            default = mkGradleApp "assembleDebug" gradleTasks.assembleDebug;
            studio = {
              type = "app";
              program = lib.getExe (
                pkgs.writeShellApplication {
                  name = "studio";
                  runtimeInputs = [
                    jdk
                    androidSdk
                    pkgs.android-studio
                  ];
                  text = ''
                    export ANDROID_HOME="${sdk}"
                    export ANDROID_SDK_ROOT="${sdk}"
                    export JAVA_HOME="${javaHome}"
                    export GRADLE_OPTS="-Dorg.gradle.project.android.aapt2FromMavenOverride=${aapt2}"
                    exec android-studio "$@"
                  '';
                }
              );
            };
          };
        };
    };
}
