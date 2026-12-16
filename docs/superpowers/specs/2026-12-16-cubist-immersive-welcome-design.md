# Immersive Cubist welcome screen

## Intent

Keep the Cubist painting behind the welcome content at every window size so
the screen feels immersive while the text remains readable.

## Approaches

- Use the painting as a full-window background beneath the existing welcome
  content. **Chosen by the user ("essayons immersif").**
- Keep the painting confined to a backdrop around the content, leaving solid
  margins. This is less immersive and was not selected.

## Design

- Keep the current 50% image opacity and light/dark image selection.
- Make the background image cover the entire welcome page and remain behind all
  content at every width.
- Center the existing Jami logo horizontally, with its top edge 32 px from the
  page top; preserve its current rendered size.
- Keep the existing action order and raise the logo/content stack from the top.
- Increase the three `WelcomeButton` action labels (`Get started`, `I am
  already on Jami`, `Advanced`) by 2 px: primary 17 to 19 px, others 15 to 17
  px. Since `WelcomeButton` is shared with identity creation and choice
  dialogs, make the larger size opt-in and enable it only for these three
  welcome actions. This interprets "etc." as the other primary welcome
  actions; claim tags, About, language controls, and other `WelcomeButton`
  instances remain unchanged.

## Validation

Build and relaunch the client. Verify the image is behind the content in narrow
and wide layouts, the logo top margin is 32 px, and the action labels remain
legible. The latest host QML run had 4 failures in `AllSharedServices`; rerun
and report them without attributing them to this layout change absent evidence.
