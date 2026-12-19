# Bundled typography

Retrieved December 17, 2026. Both families are distributed under the SIL Open Font License 1.1; complete license files are included in this directory.

| Family | Files | Source |
| --- | --- | --- |
| Nunito | `Nunito.ttf` (400), `Nunito-600.ttf`, `Nunito-700.ttf`, `Nunito-800.ttf`, `Nunito-900.ttf` | Google Fonts CSS API `https://fonts.googleapis.com/css2?family=Nunito:wght@400;600;700;800;900`; returned TrueType assets under `https://fonts.gstatic.com/s/nunito/v32/` |
| Noto Sans Ethiopic | `NotoSansEthiopic.ttf` (400), `NotoSansEthiopic-700.ttf` | Google Fonts CSS API `https://fonts.googleapis.com/css2?family=Noto+Sans+Ethiopic:wght@400;700`; returned TrueType assets under `https://fonts.gstatic.com/s/notosansethiopic/v50/` |

License sources: `https://raw.githubusercontent.com/google/fonts/main/ofl/nunito/OFL.txt` and `https://raw.githubusercontent.com/google/fonts/main/ofl/notosansethiopic/OFL.txt`.

The files are bundled for offline rendering. Explicit static weights provide consistent weight selection across Flutter devices and screenshot tests. Ethiopic serves as the fallback for the Latin UI font. Physical-device rendering and native-speaker typography review remain release checks.

Phase 17 also registers the same unmodified `Nunito.ttf` bytes under the web
engine's internal `Roboto` fallback family. This is an application alias, not a
new or modified font. It prevents the pinned CanvasKit engine from downloading
an implicit default face from Google. Missing-glyph fallback requests are limited
to the app origin and the document policy blocks third-party font/connections.
No additional font asset or license was introduced.

## Platform icon font

Phase 02 adds the pinned Flutter template's `cupertino_icons` 1.0.8 package for platform controls. Its `assets/CupertinoIcons.ttf` is bundled through the package declaration; the SHA-256 of the package archive is pinned in `pubspec.lock`. Source: [Flutter packages, Cupertino icons](https://github.com/flutter/packages/tree/main/third_party/packages/cupertino_icons). The package's MIT license is retained as [CupertinoIcons-MIT.txt](CupertinoIcons-MIT.txt). App-owned illustrated icons continue to use the original Fidel icon set.
