# Asset intake
The existing mascot artwork is recorded in `docs/mascot-asset-import.md`. The new landscapes, activity illustrations, and monoline icons are drawn directly in Flutter Canvas code and bundled with the app.

`fonts/` contains Nunito (400, 600, 700, 800, 900) and Noto Sans Ethiopic (400, 700), with their SIL Open Font License texts. Font assets were retrieved from the Google Fonts CSS API and fonts.gstatic.com; license texts come from the corresponding `ofl/nunito` and `ofl/notosansethiopic` directories in the google/fonts repository. See `fonts/SOURCES.md` for asset source details. Fonts are registered in pubspec.yaml and work offline. No assets are downloaded at runtime.

No unreviewed pronunciation recording is bundled. Native recordings still require provenance, redistribution rights, and educator approval before registration.
