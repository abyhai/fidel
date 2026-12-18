# Stable browser update adoption

The pinned Flutter loader normally adds a random build token to its worker URL. An older cached bootstrap can install new worker bytes under its old token; a later bootstrap can then register identical bytes under another token and show a redundant update notice.

The shipped classic bootstrap now uses the exact scoped canonical worker URL for new installs and preserves an existing controller URL only when it is that canonical URL or has one literal ASCII numeric v parameter. Unavailable controller access falls back safely. Payload revision validation, natural last-tab activation, offline caches and IndexedDB are unchanged. No forced activation or storage clearing is added.

Validation: eight VM tests execute the shipped bootstrap, covering URL rejection, denied access, pinned-loader settings and startup errors. Canonical and legacy-token fixtures in actual Chrome/Edge retain failed-install, two-tab, last-tab, saved-data and origin-stopped offline assertions. Reopening and reloading B with a new token must leave no duplicate waiting worker. Fixtures use synthetic data and a loader stub; CI also builds and exercises the actual Flutter application.
