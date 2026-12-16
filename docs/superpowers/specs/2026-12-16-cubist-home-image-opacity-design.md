# Cubist welcome image opacity

## Intent

Make the text on the narrow welcome screen easier to read over the Cubist
painting by setting the painting opacity to 50%.

## Approaches

- Set `opacity: 0.5` on the welcome painting `Image`; this is direct, keeps text
  crisp, and leaves the image resource unchanged. **Chosen.**
- Add a translucent overlay over the painting; this adds an extra layer and
  does not directly express the requested image transparency.
- Modify the image assets; this is less reversible and would affect every use
  of those resources.

## Scope and constraints

Only the home painting in `WelcomePage.qml` changes. Its text remains fully
opaque. The separate identity-creation painting, theme resources, layout, and
accessibility behavior remain unchanged.

## Validation

Build the `jami` target and verify the updated QML in the installed application.
