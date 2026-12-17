# Offline foundation — first increment
This PR introduces pure Dart domain models and repository contracts. MemoryProfileRepository is a test double, not persistent storage. No UI or personal data collection is added.
Next: Drift SQLite schema, migrations and transaction tests; profile-scoped progress keyed by profile ID and glyph; Riverpod dependency injection; parent-gated profile creation/deletion; backup validation and durable settings. Keep profile IDs opaque and age bands coarse. Do not store names, birthdates, or analytics by default.
Mastery is provisional: three independent correct attempts; assisted attempts reset streak, an explicit refinement of the prototype rule. Educator approval remains pending.
Native platform wrappers, fonts, original asset/source import, and device builds remain open. CI must pass before merge.
