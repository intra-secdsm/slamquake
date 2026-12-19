# Android TV / Google TV build

Status: **experimental**. The game builds as an Android APK that shows up on the Google TV home
screen and is played with Bluetooth gamepads. Nothing has been tuned for TV-box hardware yet:
`tools/android.sh bench` is the way to measure it.

## What's different on Android

- **Renderer:** Android uses the Compatibility renderer (OpenGL ES 3)
  (`rendering/renderer/rendering_method.mobile` in `project.godot`). Budget TV boxes have small
  Mali GPUs, and this renderer usually runs best on them. It has no volumetric haze, SSAO or
  subsurface scattering, and the arena comes out darker than on desktop (mostly the
  shadow-casting key light). A release APK can't switch renderers at launch: to compare with the
  Mobile (Vulkan) renderer, export once with `rendering_method.mobile="mobile"`.
- **Graphics default to Low** on Android: no MSAA, and the 3D picture is drawn at about 720 lines
  whatever the screen height (2/3 size on a 1080p TV, less on a tall phone screen) and upscaled. Menus and the HUD stay sharp. Options > Graphics can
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
tools/android.sh bench 30 -- --scale3d=0.33 --crowd_rows=0 --no_shadows   # experiments
tools/android.sh log                # the game's output
```

A release build ignores arguments sent with the launch intent, so `run` and `bench` write the
game arguments to `Android/data/<package>/files/dev_args.txt` on the box; the game reads that
file once at startup and deletes it. `bench` prints the frame rate, then the average process step
(Godot's `TIME_PROCESS`, which counts more than the game's own logic), physics step and render
CPU times (GPU time too on the Vulkan renderer). `--crowd_rows=N` and
`--no_shadows` are for performance experiments.

### Measured on an onn 4K Plus (Amlogic S905X5M, Mali-G310, 2 GB, 32-bit Android 14)

CPU vs CPU singles, 30 s runs, 2026-12-19:

| Renderer | Setup | FPS | GPU ms | Process ms |
|---|---|---|---|---|
| Compatibility | default (720 lines) | 6.4 | (not measurable) | 32 |
| Compatibility | 360 lines | 10.6 | | 33 |
| Vulkan Mobile | default (720 lines) | 6.6 | 106 | |
| Vulkan Mobile | 360 lines | 13.4 | 66 | |
| Vulkan Mobile | no crowd | 9.8 | 94 | |
| Vulkan Mobile | no key-light shadow | 8.4 | 110 | |
| Vulkan Mobile | no crowd, no shadow, 360 lines | 18.0 | 48 | |

The GPU cost is mostly neither resolution nor crowd nor shadows. The TV build is parked: making
this box playable would need a separate low-end mode.

### Measured on a Galaxy Z Fold2 (Snapdragon 865, Adreno 650, 12 GB, Android 13)

Compatibility renderer, CPU vs CPU singles, inner screen (2208x1768) in landscape, 2026-12-19:

| Setup | 3D scale | FPS |
|---|---|---|
| 2/3 size (1180 lines, the old Low) | 0.67 | 21.5 |
| 2/3 size, no crowd, no shadow | 0.67 | 29.4 |
| 720 lines (Low now) | 0.41 | 33.2 |
| 1/3 size (590 lines) | 0.33 | 40.6 |

The phone's frame rate follows the pixel count, which is why Low aims at a line count rather
than a fraction of the screen. A Bluetooth gamepad works in the menus and in matches.

Pair the Bluetooth gamepads in Settings > Remotes & Accessories.
