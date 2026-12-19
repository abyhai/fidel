# Gradle launcher provenance

The Android project originates from Flutter 3.27.4, revision `d8a9f9a52e5af486f80d932e838ee93861ffd863`. Phase 19 prepares Gradle 8.13, Android Gradle Plugin 8.13.2, Kotlin 2.3.10 and explicit compile/target API 36 while retaining Flutter 3.27.4 and Android minimum API 21.

The SDK's generated launcher JAR identifies itself as Gradle 2.10. The committed launcher JAR and scripts instead come from the official [Gradle v8.3.0 source tag](https://github.com/gradle/gradle/tree/v8.3.0), so the launcher can enforce `distributionSha256Sum`. The launcher bytes remain unchanged; the reviewed properties now select Gradle 8.13 and verify its official distribution hash. The Flutter SDK remains unchanged.

| File | Source | SHA-256 |
| --- | --- | --- |
| `gradle-wrapper.jar` | [Official launcher](https://raw.githubusercontent.com/gradle/gradle/v8.3.0/gradle/wrapper/gradle-wrapper.jar) | `0336f591bc0ec9aa0c9988929b93ecc916b3c1d52aed202c7381db144aa0ef15` |
| `../../gradlew` | [Unix launcher](https://raw.githubusercontent.com/gradle/gradle/v8.3.0/gradlew) | `c59077d86591a8b03eafbbb3cb490022d896ebf13ec8324cbbd1c9754a4fdd87` |
| `../../gradlew.bat` | [Windows launcher](https://raw.githubusercontent.com/gradle/gradle/v8.3.0/gradlew.bat) | `3f241e2340e5254a0847f76840bc68440ae31cf63b5a15c7ecd4e1363329a403` |

The JAR checksum and complete Gradle 8.13 distribution checksum are verified against [Gradle's published release checksums](https://gradle.org/release-checksums/). `gradle-wrapper.properties` pins the complete distribution to `fba8464465835e74f7270bbf43d6d8a8d7709ab0a43ce1aa3323f73e9aa0c612`. The launchers retain their Apache notices, and [the upstream license](LICENSE) is included.

Keep `gradlew` executable in Git. Local SDK paths, downloaded distributions, build caches and signing keys are excluded from source control. Debug signing uses the Android plugin's local development key; production release signing remains unconfigured.
