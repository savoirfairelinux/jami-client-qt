# Cubist Welcome Image Opacity Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make welcome-screen text easier to read over the Cubist painting by setting the painting opacity to 50%.

**Architecture:** Set `opacity: 0.5` on the welcome painting `Image` in `WelcomePage.qml`. Its text is a separate sibling and remains fully opaque; the identity-creation painting is untouched.

**Tech Stack:** Qt Quick/QML, CMake, Ninja

**Spec:** `docs/superpowers/specs/2026-12-16-cubist-home-image-opacity-design.md`

## Global Constraints

- Change only the home painting opacity to `0.5`.
- Keep the welcome text fully opaque.
- Do not change the separate identity-creation painting or theme resources.

## Review Focus

- Narrow layout overlays text on the painting; verify the text remains crisp.
- Wide layout keeps the existing split layout while the painting is faded.
- Light and dark themes keep their current image-source selection.
- Identity creation keeps its separate calm painting unchanged.
- Image loading and accessibility behavior remain unchanged.

---

### Task 1: Fade the welcome painting and deploy it

**Files:**
- Modify: `src/app/wizardview/components/WelcomePage.qml`

**Interfaces:**
- Consumes: `JamiTheme.welcomePaintingHome`
- Produces: the same painting rendered at opacity `0.5`; all sibling content remains unchanged.

- [x] **Step 1: Set the welcome painting opacity**

Add `opacity: 0.5` to the existing `Image` with `id: painting`. Do not change
the identity-creation page or image resources.

- [x] **Step 2: Build the application**

Run: `cmake --build build-global --target jami`

Expected: build exits successfully.

- [x] **Step 3: Install and relaunch**

Install with `sudo -n cmake --install build-global`, stop the current Jami
process, then relaunch `/usr/local/bin/jami -d` from `/` with a dedicated log
under `/home/cyrille`.

- [x] **Step 4: Verify the running build**

Confirm the process is active, the log is being written, and the changed image
does not introduce QML startup errors.

- [x] **Step 5: Commit the change**

```bash
git add src/app/wizardview/components/WelcomePage.qml \
  docs/superpowers/specs/2026-12-16-cubist-home-image-opacity-design.md \
  docs/superpowers/plans/2026-12-16-cubist-welcome-opacity.md
git commit -m "ui: dim Cubist welcome image" \
  -m "Co-authored-by: Copilot <223556219+Copilot@users.noreply.github.com>"
```
