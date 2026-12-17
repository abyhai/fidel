# Reproducible native baseline

This increment provides a manually dispatched workflow to generate Android/iOS wrappers and the resolved pubspec.lock using the pinned Flutter SDK 3.27.4. It runs analysis and tests before packaging a review artifact. No repository write permission is granted.

After merge, run Generate native baseline from main. Download the artifact and inspect every file for machine-local paths, secrets, generated caches, licensing and provisional application identifiers. Import reviewed wrappers and lockfile in a separate PR, update bootstrap and CI to use committed wrappers, and validate both native builds. Use lockfile enforcement in CI after import. Do not treat generated wrappers as reviewed production configuration.

Current limitations: workflow has not run, wrappers and lockfile are not yet committed, permanent identifiers and signing require owner approval. The GitHub connector does not expose workflow dispatch in this session. No production deployment.
