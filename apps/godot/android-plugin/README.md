# Google sign-in plugin (Android)

Kotlin source of the `RevoltGoogleSignIn` Godot Android plugin. The client calls it from `scripts/platform/google_sign_in.gd`;
without the compiled library the game simply keeps "Link Google" on Later.

Build on a machine with the Android SDK and JDK 17 (the cloud cannot download the SDK):

```
cd apps/godot/android-plugin/google-signin
gradle assembleRelease          # or any Gradle 8.x
mkdir -p ../../addons/RevoltGoogleSignIn/bin
cp build/outputs/aar/google-signin-release.aar ../../addons/RevoltGoogleSignIn/bin/RevoltGoogleSignIn.aar
```

Then in Godot: enable the plugin under Project Settings > Plugins, make sure Android's Gradle build is on (it already is),
set `revolt/google/web_client_id` in `project.godot`, and export. The `.aar` is not committed.
The Credential Manager libraries come in through the AAR's Gradle dependencies (resolved by Godot's own Gradle build).

## RevoltNotices

The same library holds a second plugin, `RevoltNotices` (`src/main/java/com/revolt/game/notices`): notifications the phone shows by itself at a set time. `plan(channel, json)` replaces the
list, `cancelAll()` clears it, `isAllowed()` and `askPermission()` are Android 13's permission. No server and no Firebase. The game's side is `scripts/platform/notices.gd`.
