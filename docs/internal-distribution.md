# Internal distribution

The manually dispatched Internal Android preview workflow builds a debug APK from the selected ref, after analysis and tests pass. Download the artifact from the successful Actions run; it is retained for seven days. Unzip the artifact and install the APK on an authorized Android test device. Debug signing is for internal testing only. No store upload, production credentials or payment processing.

Record the commit SHA, device, OS, test date, and observed defects. Test cold start offline, family profiles, library, matching, train, word builder, personalized practice and parent report. Do not use real child data in test reports. iOS simulator validation remains in native-build.yml; physical iOS distribution requires reviewed identifiers, signing and an authorized Apple account.

Platform wrappers are generated temporarily by the existing bootstrap script. Permanent wrappers, dependency lockfile, release signing, version policy and store submission remain pending. Owner approval and all release-readiness gates are required before commercial distribution.
