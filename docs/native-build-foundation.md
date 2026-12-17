# Native build foundation

The earlier foundation generated temporary Android/iOS projects in CI. Phase 02 replaces that workflow with reviewed permanent native projects, owner-approved `com.fidelkids.app` identifiers, Fidel branding and enforced dependency resolution. See [native configuration and actual validation status](native-configuration.md).

The previous temporary-wrapper build evidence remains historical. Permanent-project builds, the actual CocoaPods lock/integration and clean-source checks must pass on the current candidate. No signing secrets, store submission, physical-device certification or release approval follows from importing wrappers.
