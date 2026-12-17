# Sunset Landscape Welcome Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the immersive welcome page's Cubist art with the approved ocean-sunset photograph while keeping the text readable in both themes.

**Architecture:** Bundle the selected Unsplash photograph as a local Qt resource and use it in both themes. Keep the existing 50% full-bleed image, then add a theme-colored gradient scrim between the image and welcome content; keep the existing onboarding layout and copy.

**Tech Stack:** Qt 6, QML, Qt Quick Test, CMake/Ninja, daemon contrib makefiles.

**Spec:** `docs/superpowers/specs/2026-12-16-sunset-landscape-welcome-design.md`

## Global Constraints

- Bundle the photograph locally; do not load it from the network at runtime.
- Use one copy of the photograph in both themes and retain 50% image opacity.
- Keep the full-bleed immersive composition and `PreserveAspectCrop`.
- Use a subtle theme-aware gradient, not an opaque panel, and keep theme-dependent text colors.
- Keep the image subject and sunset horizon visible at narrow and wide window sizes.
- Do not change onboarding copy, action order, logo size, account flows, or the immersive layout.

## Review Focus

- The image remains available offline and is the bundled resource: test its QRC URL and `Image.Ready` status.
- Theme changes must retain the same image and update the scrim: test both themes and restore the original theme after the test.
- Narrow and wide layouts must keep the image, scrim, and content full-bleed and correctly layered: extend the existing 600/900 px test to 1600 px and verify centered cropping.
- The top-left back button must remain above the scrim and usable: assert its z-order above the scrim.
- The welcome title and actions must remain legible over the photo in both themes: visually inspect the installed app in light and dark themes.

---

### Task 1: Replace the welcome artwork and add the theme-aware scrim

**Files:**
- Create: `resources/images/welcome_sunset.jpg`
- Modify: `src/app/net/jami/Constants/JamiTheme.qml`
- Modify: `src/app/wizardview/components/WelcomePage.qml`
- Test: `tests/qml/src/tst_WizardWelcomePage.qml`
- Generated during CMake configure: `src/app/resources.qrc`, `src/app/net/jami/Constants/JamiResources.qml`
- Preserve and commit source credit: `docs/superpowers/specs/2026-12-16-sunset-landscape-welcome-design.md`

**Interfaces:**
- Consumes: `JamiTheme.welcomeBackground`, `JamiTheme.darkTheme`, and the QRC-generated `JamiResources` singleton.
- Produces: `JamiResources.welcome_sunset_jpg`, a shared `JamiTheme.welcomePaintingHome` URL for both themes, and a `welcomeImageScrim` QML item discoverable by `objectName`.

- [x] **Step 1: Add focused QML assertions**

In `tst_WizardWelcomePage.qml`, import `net.jami.Constants 1.1` and add
`test_sunsetImageIsBundledAndScrimTracksTheme()` to assert:
- `welcomePainting.source` equals `JamiResources.welcome_sunset_jpg`, its status becomes `Image.Ready`, and its opacity remains `0.5`.
- The image source is identical after `JamiTheme.setTheme(false)` and `JamiTheme.setTheme(true)`.
- The middle gradient stop's color changes between themes; restore the original theme in a `finally` block.

Extend `test_fullBleedPaintingAtNarrowAndWideWidths()` to cover 600, 900, and 1600 px; check that the scrim matches the page width, centered vertical cropping preserves the subject, and the painting, scrim, content, and back button have increasing z-order.

- [x] **Step 2: Run the focused test and confirm it fails**

Configure a separate test build so `BUILD_TESTING` does not affect the production build:

```bash
cmake -S . -B .build-tests -G Ninja \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_PREFIX_PATH=/usr/lib/libqt-jami \
  -DBUILD_TESTING=ON \
  -DBUILD_CONTRIB=OFF \
  -DWITH_DAEMON_SUBMODULE=ON \
  -DWITH_WEBENGINE=ON \
  -DCMAKE_EXE_LINKER_FLAGS=-Wl,--allow-multiple-definition
cmake --build .build-tests --target qml_tests --parallel 32
QT_QPA_PLATFORM=offscreen .build-tests/tests/qml_tests \
  -input tests/qml/src/tst_WizardWelcomePage.qml --mutejamid
```

Expected: the new assertions fail because the sunset resource and scrim do not exist yet.

- [x] **Step 3: Add and register the selected local photograph**

Download a 2400 px JPEG from the approved Unsplash photo:

```bash
curl --fail --location --output resources/images/welcome_sunset.jpg \
  'https://images.unsplash.com/photo-1770304957519-b26cc43bfb43?fm=jpg&fit=crop&w=2400&q=85'
```

The existing CMake configure step runs `extras/scripts/gen_resources_qrc.py`, which recursively registers files under `resources/images` and generates `JamiResources.welcome_sunset_jpg`; do not edit the ignored generated QRC or singleton. Keep the photographer and source URL in the design spec as the asset record. In `JamiTheme.qml`, make `welcomePaintingHome` return that resource in both themes.

- [x] **Step 4: Add the scrim and preserve the layer order**

In `WelcomePage.qml`, retain the painting at z `0`, add a full-page `welcomeImageScrim` at z `1`, set `contentArea.z` to `2`, and set the back button to z `3`. Use `JamiTheme.welcomeBackground` for gradient colors with alpha stops `0.12`, `0.22`, and `0.38` at positions `0`, `0.55`, and `1`; mark the scrim inaccessible and leave the existing image opacity and crop behavior unchanged.

- [x] **Step 5: Run the focused tests**

Run the QML test command from Step 2 and expect all tests in `tst_WizardWelcomePage.qml` to pass. Visually inspect the installed app in Task 2, Step 3.

### Task 2: Rebuild, install, and relaunch Jami

**Files:**
- Build output: `daemon/contrib/build-x86_64-linux-gnu/prefix/`
- Build output: `build-global-sunset/`
- Install target: `/usr/local/`

**Interfaces:**
- Consumes: the QML/resource changes from Task 1 and daemon submodule `master` (`cf4f0bd75` in the current worktree).
- Produces: a production `jami` binary installed under `/usr/local/bin` and relaunched with a user-readable debug log.

- [x] **Step 1: Force a fresh contrib build in an isolated prefix**

The existing `daemon/contrib/x86_64-linux-gnu` is a symlink to a shared build outside this worktree; do not write through it or replace it. From the repository root, create a fresh ignored build directory and compile contrib into its own prefix:

```bash
mkdir -p daemon/contrib/build-x86_64-linux-gnu
cd daemon/contrib/build-x86_64-linux-gnu
../bootstrap --ignore-system-libs --prefix="$PWD/prefix"
make -j32
```

Expected: bootstrap reports no distribution-provided packages, and the fresh build compiles `dhtnet`, `opendht`, `pjproject`, and `ffmpeg` into the local prefix.

- [x] **Step 2: Build the production application**

From the repository root, configure a fresh `build-global-sunset` to resolve daemon
dependencies from the isolated contrib prefix before the existing shared
prefix, while retaining the existing Qt prefix and `BUILD_CONTRIB=OFF`:

```bash
PKG_CONFIG_PATH="$PWD/daemon/contrib/build-x86_64-linux-gnu/prefix/lib/pkgconfig" \
cmake -S . -B build-global-sunset -G Ninja \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/usr/local \
  -DWITH_DAEMON_SUBMODULE=ON \
  -DWITH_WEBENGINE=ON \
  -DENABLE_LIBWRAP=ON \
  -DCMAKE_PREFIX_PATH="/usr/lib/libqt-jami;$PWD/daemon/contrib/build-x86_64-linux-gnu/prefix" \
  -Dyaml-cpp_DIR="$PWD/daemon/contrib/build-x86_64-linux-gnu/prefix/lib/cmake/yaml-cpp" \
  -DBUILD_CONTRIB=OFF \
  -DCMAKE_EXE_LINKER_FLAGS=-Wl,--allow-multiple-definition
cmake --build build-global-sunset --target jami --parallel 32
ninja -C build-global-sunset -t commands jami | grep -F "$PWD/daemon/contrib/build-x86_64-linux-gnu/prefix"
```

Expected: the production target builds successfully and its generated commands
reference the local contrib prefix. If the `grep` has no match, stop before
installing and inspect dependency resolution; do not modify the existing shared
symlink.

- [x] **Step 3: Install and relaunch for final visual verification**

Install with `sudo cmake --install build-global-sunset`. Identify the running Jami process and stop only its specific PID, then launch `/usr/local/bin/jami -d` from `/` with `NO_COLOR=1` and `JAMI_LOG_DHTNET=1`, redirecting output to `~/jami-debug-sunset-welcome.log`. Confirm the process starts and the log is readable. Inspect at 600x700, 900x700, and 1600x700 in both themes; confirm the horizon and silhouettes remain visible and the title and actions are readable.

- [x] **Step 4: Commit the implementation and asset record**

Commit the image, theme/page changes, focused QML test, design spec, and approved plan with the message `ui: replace welcome art with sunset`. Do not stage generated QRC/singleton files, `.superpowers/` artifacts, or the pre-existing daemon submodule pointer change.
