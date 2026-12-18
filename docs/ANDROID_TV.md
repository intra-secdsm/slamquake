# Android TV / Google TV build

Status: **experimental**. The game builds as an Android APK that shows up on the Google TV home
screen and is played with Bluetooth gamepads. Nothing has been tuned for TV-box hardware yet:
`tools/android.sh bench` is the way to measure it.

## What's different on Android

- **Renderer:** Android uses the Compatibility renderer (OpenGL ES 3)
  (`rendering/renderer/rendering_method.mobile` in `project.godot`). Budget TV boxes have small
  Mali GPUs, and this renderer usually runs best on them. It has no volumetric haze, SSAO or
  subsurface scattering, and the arena comes out darker than on desktop (mostly the
  shadow-casting key light). `tools/android.sh run --vulkan` starts the same APK with the Mobile
  (Vulkan) renderer instead, for comparison on a box that supports Vulkan.
- **Graphics default to Low** on Android: no MSAA, and the 3D picture is drawn at 2/3 size (720
  lines on a 1080p screen) and upscaled. Menus and the HUD stay sharp. Options > Graphics can
  still switch to High.
- **Controls:** gamepads work as on desktop (pad N is player N). The remote's D-pad and select
  button move around the menus, and its Back button acts like Esc: it backs out of menus and
  pauses a match instead of quitting the app. The Fullscreen option is hidden.
- **Launcher:** the APK carries the Android TV launcher entry (`package/show_in_android_tv`), so
  it appears among the apps on Google TV. It has no 320x180 TV banner yet, so the launcher shows
  the app icon. The icons are cut from the box art by `tools/android_icons.py`.

## One-time setup on the build machine

1. **Android SDK** (command-line tools only; Android Studio is not needed) in `~/Android/Sdk`:
   download `commandlinetools-linux-*_latest.zip` from
   <https://developer.android.com/studio#command-line-tools-only>, unzip it so that
   `~/Android/Sdk/cmdline-tools/latest/bin/sdkmanager` exists, then:

   ```sh
   yes | ~/Android/Sdk/cmdline-tools/latest/bin/sdkmanager --licenses
   ~/Android/Sdk/cmdline-tools/latest/bin/sdkmanager "platform-tools" "build-tools;36.1.0" "platforms;android-36"
   ```

   A JDK 17 or newer is needed too. The Gradle build downloads the rest on its first run.
2. **Godot editor settings** (Editor > Editor Settings > Export > Android): Android SDK path
   `~/Android/Sdk`, the Java SDK path, and a debug keystore (generate one with `keytool` if
   Godot hasn't).
3. **Release keystore**, kept out of the repo. Losing it means uninstalling the game (and its
   saves) before a build signed with a new key will install.

   ```sh
   mkdir -p ~/.config/slamquake-android && chmod 700 ~/.config/slamquake-android
   keytool -genkeypair -keystore ~/.config/slamquake-android/release.keystore -alias slamquake \
     -keyalg RSA -keysize 4096 -validity 20000 -dname "CN=SLAMQUAKE"
   ```

   Then write `~/.config/slamquake-android/keystore.env` (mode 600):

   ```sh
   GODOT_ANDROID_KEYSTORE_RELEASE_PATH=<home>/.config/slamquake-android/release.keystore
   GODOT_ANDROID_KEYSTORE_RELEASE_USER=slamquake
   GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=<the password>
   ```

## Building

```sh
tools/export.sh "Android TV"      # -> build/android/slamquake.apk
```

The export uses Godot's Gradle build. The plain APK template can't add the TV launcher entry.
The script reinstalls the build template into `game/android/` (git-ignored) on every export.

## Setting up the box (once)

1. Settings > System > About: select **Android TV OS build** 7 times to turn on developer options.
2. Settings > System > Developer options: turn on **USB debugging** and **Wireless debugging**.
3. On the computer, pair (Wireless debugging > Pair device with pairing code shows an IP,
   port and code), then connect (the IP and port shown on the Wireless debugging screen itself;
   they're not the pairing ones):

   ```sh
   tools/android.sh pair 192.168.x.y:PAIRPORT CODE
   tools/android.sh connect 192.168.x.y:PORT
   tools/android.sh info             # chip, RAM, GPU, screen
   ```

   The box asks you to allow debugging from this computer the first time. Older boxes without
   Wireless debugging usually accept `tools/android.sh connect 192.168.x.y:5555` once USB
   debugging is on.

## Playing and measuring

```sh
tools/android.sh install
tools/android.sh run                # or launch SLAMQUAKE! from the Google TV apps row
tools/android.sh bench              # CPU vs CPU singles match, prints the frame rate after 60 s
tools/android.sh bench --vulkan     # the same with the Mobile (Vulkan) renderer
tools/android.sh log                # the game's output
```

Pair the Bluetooth gamepads in Settings > Remotes & Accessories.
