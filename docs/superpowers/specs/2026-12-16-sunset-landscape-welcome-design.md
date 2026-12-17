# Sunset Landscape Welcome Design

## Intent

Replace the Cubist welcome image with a warm ocean-sunset scene, giving the
immersive welcome page a more human, inviting mood while keeping its text
readable.

## Approaches

- **Full-screen photograph with a light gradient scrim — selected by the user
  (`photo-gradient`).** Use the Unsplash photograph by Manuel González Asturias,
  SJ, showing silhouettes against a vivid sunset over the ocean. Keep the
  image immersive and use a subtle theme-aware gradient instead of a solid
  panel.
- Full-screen photograph with a translucent panel behind the copy. This gives
  more predictable contrast but makes the image feel less immersive.
- Commission or draw a stylized sunset illustration. This would fit Jami's
  visual identity and be easy to tune, but the user asked to find a landscape
  image.

## Design

- Replace the Cubist painting with the selected ocean-sunset photograph:
  <https://unsplash.com/photos/silhouettes-of-people-watching-a-vibrant-sunset-over-the-ocean-SU-aHFX45nQ>
- Source credit: Manuel González Asturias, SJ, via Unsplash. The source page
  identifies the photo as usable under the Unsplash License; include the
  photographer and source URL in the asset record.
- Bundle the image as a local Jami resource; the app must not load it from the
  network at runtime.
- Keep the full-bleed immersive composition, 50% image opacity, centered logo,
  32 px top margin, and enlarged welcome actions from the preceding design.
- Use one copy of the photograph in both themes. Apply a subtle theme-aware
  gradient behind the content while keeping the existing theme-dependent text
  colors; do not add an opaque card.
- Preserve the image subject and sunset horizon under the existing
  `PreserveAspectCrop` behavior at narrow and wide window sizes.

## Non-goals

- Change onboarding copy, action order, logo size, account flows, or the
  immersive layout.
- Add runtime image downloads, a user-selectable wallpaper setting, or a new
  image-generation workflow.

## Validation

Verify the bundled image is used locally, the silhouette and horizon remain
visible at narrow and wide sizes, and the theme-aware scrim keeps the welcome
title and actions readable. Run the focused wizard welcome QML tests and the
production Jami build.
