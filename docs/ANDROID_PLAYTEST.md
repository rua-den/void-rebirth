# Android playtest export

Preset "Android Playtest": arm64, landscape, immersive, package `com.ruaden.voidrebirth.playtest`. The internet permission exists only because the local save lease binds a loopback socket.

1. Export with Godot 4.8 and its Android templates. Keystore data stays in the ignored `.godot/export_credentials.cfg`, never in the repository.
2. Run `python tools/release/normalize_android_apk.py EXPORTED.apk ANDROID_TEMPLATE.apk OUTPUT.apk`. It repairs three malformed manifest attributes written by the 4.8 exporter and removes the old signature.
3. Run `zipalign`, then sign OUTPUT.apk with `apksigner`. An unsigned file does not install.

Do not run the script with `python -O`; its input checks are assertions.

Status 2026-12-23: carried over from `work/android-fullscreen-v101`. Export, install and play on a device were NOT_RUN on the current code.
