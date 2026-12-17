# Welcome Action Balance Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Rebalance the welcome page around a vertically centered primary action and bottom-pinned utility controls.

**Architecture:** Split the page's single column into anchored logo, action, and utility regions in `WelcomePage.qml`. Keep shared `WelcomeButton` styling unchanged and constrain only the primary action instance.

**Tech Stack:** Qt 6, QML, Qt Quick Test, CMake/Ninja.

**Spec:** `docs/superpowers/specs/2026-12-16-welcome-action-balance-design.md`

## Global Constraints

- Keep the logo's top edge at 64 px.
- Center the "Get started" button's vertical midpoint on the page.
- Set the primary button's width to 360 px, subject to available screen width.
- Remove bold weight only from "By word of mouth."
- Add a 16 px supplement between the title and "Get started" and between "Advanced" and claims.
- Keep the language control at the bottom and "About Jami" immediately above it.
- Preserve action copy, order, image, scrim, theme colors, and shared button defaults.

## Review Focus

- Short window heights: the primary center and bottom controls must not overlap; pin tests at 700 px, the current target height.
- Narrow windows: the primary width must shrink to available content width rather than overflow; test 380 px and 600 px.
- Wide windows: the 360 px primary width must stay visually compact; test 1600 px.
- Theme changes: text weight and control ordering must remain stable; test the title weight and positions only.
- Shared controls: only the welcome-page primary button changes; existing shared-button defaults must keep passing.

---

### Task 1: Rebalance the welcome page hierarchy

**Files:**
- Modify: `src/app/wizardview/components/WelcomePage.qml`
- Test: `tests/qml/src/tst_WizardWelcomePage.qml`

**Interfaces:**
- Consumes: existing `welcomeLogo`, `newAccountButton`, `btnAboutPopUp`, and `langComboBoxSetting` objects.
- Produces: a primary action centered on `root.height / 2`, a 360 px maximum-width pill, regular title weight, and a bottom utility stack ending at the page bottom.

- [x] **Step 1: Add focused layout assertions**

Add `test_primaryActionIsCenteredAndCompact()` to assert:
- `Math.round(newAccountButton.mapToItem(uut, 0, height / 2).y)` equals `Math.round(uut.height / 2)`.
- `newAccountButton.width` equals `348` at 380 px and `360` at 600, 900, and 1600 px.
- `introduction.font.bold` is false.

Add `test_utilitiesStayOrderedAtBottom()` to assert:
- `langComboBoxSetting.mapToItem(uut, 0, height).y` equals `uut.height`.
- `btnAboutPopUp` is immediately above the language control without overlap.

Add `test_actionsHaveMoreVerticalBreathingRoom()` to assert 48 px between the
title and primary action, and 28 px between Advanced and claims.

- [x] **Step 2: Run the focused test and confirm it fails**

Run:

```bash
QT_QPA_PLATFORM=offscreen .build-tests/tests/qml_tests \
  -input tests/qml/src/tst_WizardWelcomePage.qml --mutejamid
```

Expected: the new tests fail because the primary button is near the top, is full-width, and the language control is not bottom-pinned.

- [x] **Step 3: Split and position the welcome layout**

In `WelcomePage.qml`, keep the logo at the top. Place the title, actions, and claims in an anchored column whose y position is calculated to center `newAccountButton` vertically. Give only `newAccountButton` a 360 px maximum preferred width. Place About and language controls in a bottom-anchored column with About first and language last, with no extra bottom margin. Set the title's `font.bold` to false.

Increase the title-to-primary separation by 16 px and the
Advanced-to-claims separation by 16 px.

Calculate `preferredHeight` from the space required above and below the
centered primary action, including a 16 px clearance before the utility
column, so the independent regions cannot overlap at the 600 px minimum
viewport height.

- [x] **Step 4: Run focused and complete QML tests**

Run the Step 2 focused command and then:

```bash
ctest --test-dir .build-tests -R '^Qml_Tests$' --output-on-failure
```

Expected: focused tests pass. The full suite may retain the known four pre-existing `AllSharedServices` failures; no additional failures are acceptable.

- [x] **Step 5: Build, install, relaunch, and verify**

Build the production target, install to `/usr/local`, stop only the current Jami PID, and relaunch from `/` with logs at `~/jami-debug-welcome-balance.log`. Capture 600x700, 900x700, and 1600x700 for visual confirmation.

- [x] **Step 6: Commit**

Commit only the welcome page, focused test, spec, and plan with the subject `ui: center welcome primary action`.

---

### Task 2: Increase the action spacing again

**Files:**
- Modify: `src/app/wizardview/components/WelcomePage.qml`
- Test: `tests/qml/src/tst_WizardWelcomePage.qml`

**Interfaces:**
- Consumes: the existing 48 px title/primary gap and 28 px Advanced/claims gap.
- Produces: 80 px and 60 px gaps respectively, without changing the 360 px primary width or utility anchoring.

- [x] **Step 1: Update the spacing assertions**

Change `test_actionsHaveMoreVerticalBreathingRoom()` to expect 80 px between
the title and primary action and 60 px between Advanced and claims.

- [x] **Step 2: Run the focused test and confirm it fails**

Run:

```bash
QT_QPA_PLATFORM=offscreen .build-tests/tests/qml_tests \
  -input tests/qml/src/tst_WizardWelcomePage.qml --mutejamid
```

Expected: only the spacing assertion fails because the current gaps are 48 px
and 28 px.

- [x] **Step 3: Add 32 px to both QML margins**

In `WelcomePage.qml`, set `introduction.Layout.bottomMargin` to 68 and
`claims.Layout.topMargin` to 60. Recalculate and preserve the non-overlap
behavior through `preferredHeight`.

- [x] **Step 4: Run focused tests and build production**

Run the Step 2 command and `cmake --build build-global-sunset --target jami
--parallel 32`. Expected: 12 focused tests pass and the production target links.

- [x] **Step 5: Install, relaunch, and commit**

Install the new binary, relaunch Jami with
`~/jami-debug-welcome-balance.log`, and commit the page, test, spec, and plan
with subject `ui: increase welcome action spacing`.

If larger margins make `preferredHeight` exceed 700 px, retain the requested
80/60 px gaps and reclaim only internal claim spacing: use a 2 px gap before the
secondary link, 2 px between claim rows, and 4 px total extra height per claim
pill. Add a focused assertion that `preferredHeight <= 700`.

---

### Task 3: Lower the welcome logo

**Files:**
- Modify: `src/app/wizardview/components/WelcomePage.qml`
- Test: `tests/qml/src/tst_WizardWelcomePage.qml`

**Interfaces:**
- Consumes: the existing top-anchored logo column and 700 px viewport
  constraint.
- Produces: a logo whose top edge is 64 px below the page.

- [x] **Step 1: Update the logo position assertion**

Change `test_welcomeLogoHas32pxTopMargin()` to require a 64 px top margin.

- [x] **Step 2: Run the focused test and confirm it fails**

Run the focused `tst_WizardWelcomePage.qml` test and confirm the new assertion
fails because the logo is still 32 px from the top.

- [x] **Step 3: Lower the logo column**

Set the logo column's y position to 64 px and keep the `preferredHeight`
calculation based on the same value.

- [x] **Step 4: Verify layout and build**

Run the focused test, the complete QML suite, and rebuild the production
target. Confirm the preferred height remains at or below 700 px.

- [x] **Step 5: Install, relaunch, review, and commit**

Install the final binary, stop only the obsolete Jami PID, relaunch from `/`
with the existing log path, verify the process and log, and commit all welcome
layout, test, spec, and plan changes.
