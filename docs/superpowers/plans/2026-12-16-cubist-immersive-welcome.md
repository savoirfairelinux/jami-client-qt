# Immersive Cubist Welcome Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Keep the Cubist painting behind the welcome content at every window size, move the logo to the top with a 32 px margin, and slightly enlarge the welcome actions.

**Architecture:** Make the painting fill the page and explicitly layer the content above it. Keep the existing logo size and action order; give `WelcomeButton` an opt-in larger-text property so identity creation and dialog buttons retain their current sizes.

**Tech Stack:** Qt Quick/QML, Qt Quick Test, CMake, Ninja

**Spec:** `docs/superpowers/specs/2026-12-16-cubist-immersive-welcome-design.md`

## Global Constraints

- Keep the current 50% image opacity and light/dark image selection.
- Make the image cover the entire welcome page and remain behind all content at every width.
- Center the existing Jami logo horizontally, with its top edge 32 px from the page top; preserve its current rendered size.
- Increase only the three welcome action labels; other `WelcomeButton` instances remain unchanged.

## Review Focus

- Narrow and wide widths both keep the image full-bleed behind the content; test at 600 px and 900 px.
- The logo top edge remains 32 px from the page top; assert its mapped y position.
- Primary and secondary welcome actions use 19 px and 17 px text; assert both values.
- Identity-creation and choice-dialog `WelcomeButton`s retain default 17 px/15 px sizes; assert the opt-in default.
- Existing light/dark source selection, content order, and accessibility behavior remain unchanged; inspect the focused QML test and diff.

---

### Task 1: Implement the immersive welcome layout

**Files:**
- Modify: `src/app/wizardview/components/WelcomePage.qml`
- Modify: `src/app/wizardview/components/WelcomeButton.qml`
- Create: `tests/qml/src/tst_WizardWelcomePage.qml`

**Interfaces:**
- Consumes: `JamiTheme.welcomePaintingHome`, `WelcomeButton.primary`
- Produces: `WelcomeButton.largeText` (default `false`); the welcome page opts its three actions into 19 px/17 px text.

- [ ] **Step 1: Add focused QML regression tests**

In `tst_WizardWelcomePage.qml`, add tests named `test_fullBleedPaintingAtNarrowAndWideWidths`,
`test_welcomeLogoHas32pxTopMargin`, and
`test_welcomeActionsUseLargerTextAndSharedButtonsKeepDefaults`.
Assert the painting and content widths equal the page width at 600 px and
900 px, the content is layered above the painting, the logo's page-relative y
position is 32 px and centered horizontally, welcome actions use 19 px/17 px,
and the default `WelcomeButton` sizes remain 17 px/15 px.

- [ ] **Step 2: Run the focused QML test and confirm it fails**

Configure and build a separate QML test target:

```bash
cmake -S . -B .superpowers/sdd/2026-12-16-cubist-immersive-welcome/build-tests \
  -G Ninja -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_PREFIX_PATH=/usr/lib/libqt-jami \
  -DWITH_DAEMON_SUBMODULE=ON -DBUILD_CONTRIB=OFF \
  -DWITH_WEBENGINE=ON -DENABLE_LIBWRAP=ON -DBUILD_TESTING=ON \
  -DJAMI_CQFD_BUILD=ON -DJAMI_TEST_QPA_PLATFORM=offscreen \
  -DCMAKE_EXE_LINKER_FLAGS=-Wl,--allow-multiple-definition
cmake --build .superpowers/sdd/2026-12-16-cubist-immersive-welcome/build-tests \
  --target qml_tests --parallel 32
```

Then run:

```bash
QT_QPA_PLATFORM=offscreen \
  .superpowers/sdd/2026-12-16-cubist-immersive-welcome/build-tests/tests/qml_tests \
  -input tests/qml/src/tst_WizardWelcomePage.qml --mutejamid
```

Expected: the new layout and font assertions fail before implementation.

- [ ] **Step 3: Implement the full-bleed background and top-aligned content**

In `WelcomePage.qml`, make the painting fill the root, put the full-width
content area above it with a higher `z`, remove `wide`/`paintingSpace`,
split-width positioning and the obsolete narrow-height offset, and place the
existing logo at a `Layout.topMargin` of 32 px while preserving its size and
content order. Add object names `welcomePainting`, `welcomeContentArea`, and
`welcomeLogo` for the focused tests. Keep the 50% opacity and theme-dependent
source.

- [ ] **Step 4: Opt only the welcome actions into larger text**

In `WelcomeButton.qml`, add `largeText: false` and use 19 px/17 px when true,
otherwise retain the current 17 px/15 px sizes. Set `largeText: true` only on
the three top-level actions in `WelcomePage.qml`.

- [ ] **Step 5: Run the focused QML test and confirm it passes**

Run the same `qml_tests -input tests/qml/src/tst_WizardWelcomePage.qml --mutejamid`
command from Step 2.

Expected: all tests in `tst_WizardWelcomePage.qml` pass.

- [ ] **Step 6: Build, install, and relaunch**

Run `cmake --build build-global --target jami`, install with
`sudo -n cmake --install build-global`, stop the current Jami process, then
relaunch from `/` with a dedicated log under `/home/cyrille`.

- [ ] **Step 7: Commit the change**

```bash
git add src/app/wizardview/components/WelcomePage.qml \
  src/app/wizardview/components/WelcomeButton.qml \
  tests/qml/src/tst_WizardWelcomePage.qml \
  docs/superpowers/specs/2026-12-16-cubist-immersive-welcome-design.md \
  docs/superpowers/plans/2026-12-16-cubist-immersive-welcome.md
git commit -m "ui: make Cubist welcome immersive" \
  -m "Co-authored-by: Copilot (Auto) <223556219+Copilot@users.noreply.github.com>"
```
