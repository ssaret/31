# PocketCasinoVIP 2.0

Godot 4.3 project targeting Wear OS / round watch displays.

## Build

GitHub Actions workflow: `.github/workflows/build_godot_apk.yml`.

The workflow imports the project, validates scripts/scenes/shaders, runs a headless startup smoke test, exports `PocketCasinoVIP-wear.apk`, and uploads it as the `PocketCasinoVIP-wear` artifact.

Open **Actions → Build Godot APK (Wear OS)** after pushing to `main`.


Build fixes: typed Variant-return values explicitly and enabled Gradle export so minSdk 26 / targetSdk 34 are valid in Godot 4.3.

Final export adjustment: use the standard Android debug export template; min/target SDK overrides removed because Godot 4.3 supports them only in Gradle mode.
