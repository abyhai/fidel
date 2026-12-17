/// Development asset-audit entry point, not a runtime library or standalone CLI.
/// The pinned Flutter web-test virtual filesystem serves test/ and package
/// libraries, so the shared implementation stays in test/support/. The same
/// assertions run natively and in actual browsers without a production crypto
/// dependency or a second validator implementation.
library;

export '../test/support/audio_asset_validation.dart';
