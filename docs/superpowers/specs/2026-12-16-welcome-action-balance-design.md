# Welcome Action Balance Design

## Intent

Rebalance the immersive welcome page so the primary onboarding action is the
visual center of the screen and the utility controls stay at the bottom.

## Design

- Keep the logo 64 px from the top.
- Center the "Get started" button vertically in the page.
- Reduce the primary button from the 480 px content width to 360 px (25%
  shorter), while preserving horizontal centering.
- Render "By word of mouth." at the existing 34 px size without bold weight.
- Leave 80 px between the title and "Get started", and 60 px between "Advanced"
  and the first claim row.
- Keep the expanded spacing inside a 700 px-tall viewport by compacting only
  the internal claim-pill padding and row spacing.
- Place "About Jami" directly above the language control and keep the language
  control against the bottom of the page.
- Preserve the sunset image, welcome copy, action order, responsive widths, and
  existing immersive theme treatment.

## Approach

Split the welcome content into a top logo, a vertically centered action/claims
column, and a bottom utility column. This gives the primary button and bottom
controls deterministic anchors without affecting shared welcome buttons.

## Validation

Add focused QML assertions for the primary button's center, 360 px width,
normal title weight, utility ordering, and bottom anchoring. Run the focused
wizard welcome tests, then build and install the production application.
