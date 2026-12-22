import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { cpSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, realpathSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { basename, dirname, join, relative, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import test from 'node:test';
import { checkNativeConfig, pngHeader } from './check-native-config.mjs';

const repository = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const excluded = /(?:^|\/)(?:build|Pods|\.gradle|\.symlinks|xcuserdata|ephemeral)(?:\/|$)|(?:^|\/)(?:local\.properties|key\.properties|[^/]+\.(?:jks|keystore|p12|p8|mobileprovision)|Generated\.xcconfig|flutter_export_environment\.sh|[^/]+\.iml)$/;
function files(directory) {
  return readdirSync(directory, { withFileTypes: true }).flatMap((entry) => {
    const path = join(directory, entry.name);
    return entry.isDirectory() ? files(path) : [path];
  });
}
function fixture(run) {
  const base = realpathSync(tmpdir());
  const root = mkdtempSync(join(base, 'fidel-native-config-test-'));
  try {
    for (const platform of ['android', 'ios']) {
      const source = join(repository, 'mobile', platform);
      const destination = join(root, 'mobile', platform);
      cpSync(source, destination, { recursive: true, filter: (path) => !excluded.test(relative(source, path).replaceAll('\\', '/')) });
    }
    const manifest = readFileSync(join(repository, 'mobile/tool/brand-assets.json'), 'utf8');
    mkdirSync(join(root, 'mobile/tool'), { recursive: true });
    writeFileSync(join(root, 'mobile/tool/brand-assets.json'), manifest);
    for (const asset of JSON.parse(manifest).assets.filter((asset) => asset.path.startsWith('web/'))) {
      const destination = join(root, 'mobile', asset.path);
      mkdirSync(dirname(destination), { recursive: true });
      cpSync(join(repository, 'mobile', asset.path), destination);
    }
    const write = (path, content) => {
      mkdirSync(dirname(join(root, path)), { recursive: true });
      writeFileSync(join(root, path), content);
    };
    const mutate = (path, operation) => write(path, operation(readFileSync(join(root, path), 'utf8')));
    const check = () => checkNativeConfig({ root, candidatePaths: ['android', 'ios'].flatMap((platform) => files(join(root, 'mobile', platform))).map((path) => relative(root, path).replaceAll('\\', '/')) });
    run({ root, write, mutate, check });
  } finally {
    // Resolve and verify the exact owned direct child before recursive cleanup.
    const target = realpathSync(root);
    assert.equal(dirname(target), base);
    assert.ok(basename(target).startsWith('fidel-native-config-test-'));
    rmSync(target, { recursive: true, force: true });
  }
}

test('reviewed native wrappers and brand manifest validate from an isolated checkout', () => fixture(({ check }) => {
  assert.deepEqual(check().errors, []);
}));

test('Android target and compiler cannot regress below the reviewed store API', () => fixture(({ mutate, check }) => {
  const path = 'mobile/android/app/build.gradle';
  let approved;
  mutate(path, text => { approved = text; return text; });
  for (const invalid of [approved.replace('targetSdk = 36', 'targetSdk = 35'),
    approved.replace('compileSdk = 36', 'compileSdk = flutter.compileSdkVersion')]) {
    mutate(path, () => invalid);
    assert.match(check().errors.join('\n'), /reviewed API 36/);
  }
  mutate(path, () => approved);
  assert.deepEqual(check().errors, []);
}));

test('Android OS-managed backup eligibility must be explicit on the application', () => fixture(({ mutate, check }) => {
  const path = 'mobile/android/app/src/main/AndroidManifest.xml';
  let approved;
  mutate(path, (text) => { approved = text; return text; });
  for (const invalid of [
    approved.replace('android:allowBackup="true"', 'android:allowBackup="false"'),
    approved.replace('android:allowBackup="true"', ''),
    approved.replace('android:allowBackup="true"', '<!-- android:allowBackup="true" -->'),
    approved.replace('android:allowBackup="true"', '').replace('<activity', '<activity android:allowBackup="true"'),
    approved.replace('android:allowBackup="true"', 'android:allowBackup="true" android:allowBackup="false"'),
  ]) {
    mutate(path, () => invalid);
    assert.match(check().errors.join('\n'), /explicitly allow OS-managed backups/);
  }
  mutate(path, () => approved);
  assert.deepEqual(check().errors, []);
}));

test('Android custom backup overrides cannot silently replace the approved default policy', () => fixture(({ mutate, check }) => {
  const path = 'mobile/android/app/src/main/AndroidManifest.xml';
  let approved;
  mutate(path, (text) => { approved = text; return text; });
  for (const override of ['fullBackupContent="false"', 'dataExtractionRules="@xml/exclude_learning"', 'backupAgent=".CustomBackupAgent"']) {
    mutate(path, () => approved.replace('<application', `<application android:${override}`));
    assert.match(check().errors.join('\n'), /standard OS-managed backup rules/);
  }
  mutate(path, () => approved);
  assert.deepEqual(check().errors, []);
}));

test('unapproved identities and minimums fail', () => fixture(({ mutate, check }) => {
  mutate('mobile/android/app/build.gradle', (text) => text.replaceAll('com.fidelkids.app', 'com.example.app').replace('minSdk = 21', 'minSdk = 19'));
  mutate('mobile/ios/Runner.xcodeproj/project.pbxproj', (text) => text.replaceAll('com.fidelkids.app', 'com.example.app').replaceAll('IPHONEOS_DEPLOYMENT_TARGET = 13.0;', 'IPHONEOS_DEPLOYMENT_TARGET = 11.0;'));
  const errors = check().errors.join('\n');
  assert.match(errors, /namespace/); assert.match(errors, /minimum SDK/); assert.match(errors, /approved app\/test IDs/); assert.match(errors, /deployment targets/);
}));

test('release debug signing, local paths and private files fail', () => fixture(({ mutate, write, check }) => {
  mutate('mobile/android/app/build.gradle', (text) => `${text}\nsigningConfig = signingConfigs.debug\n// C:\\Users\\example\\sdk\n`);
  write('mobile/android/key.properties', 'storePassword="synthetic-test-secret"');
  write('mobile/ios/Flutter/Generated.xcconfig', 'FLUTTER_ROOT=/Users/example/flutter');
  const errors = check().errors.join('\n');
  assert.match(errors, /debug signing/); assert.match(errors, /Machine-specific path/); assert.match(errors, /private native files/); assert.match(errors, /Signing secret/);
}));

test('wrapper binary or distribution checksum drift fails', () => fixture(({ root, mutate, write, check }) => {
  const jar = readFileSync(join(root, 'mobile/android/gradle/wrapper/gradle-wrapper.jar'));
  jar[0] ^= 1;
  write('mobile/android/gradle/wrapper/gradle-wrapper.jar', jar);
  mutate('mobile/android/gradle/wrapper/gradle-wrapper.properties', (text) => text.replace(/distributionSha256Sum=[a-f0-9]+/, `distributionSha256Sum=${'0'.repeat(64)}`));
  const errors = check().errors.join('\n');
  assert.match(errors, /wrapper JAR/); assert.match(errors, /distribution SHA-256/);
}));

test('missing or nonportable CocoaPods locks fail', () => fixture(({ root, mutate, check }) => {
  mutate('mobile/ios/Podfile.lock', (text) => text.replace('COCOAPODS: 1.17.0', 'COCOAPODS: 0.0.0').replace(':path: Flutter', ':path: /outside/Flutter'));
  const errors = check().errors.join('\n');
  assert.match(errors, /reviewed 1\.17\.0 producer/);
  assert.match(errors, /portable project-relative paths/);
  mutate('mobile/ios/Podfile.lock', (text) => text.replace('/outside/Flutter', '../outside/Flutter'));
  assert.match(check().errors.join('\n'), /portable project-relative paths/);
  rmSync(join(root, 'mobile/ios/Podfile.lock'));
  assert.match(check().errors.join('\n'), /Missing native source: mobile\/ios\/Podfile\.lock/);
}));

test('Podfile changes require an updated dependency lock', () => fixture(({ mutate, check }) => {
  mutate('mobile/ios/Podfile', (text) => `${text}\n# Deliberately changed fixture source\n`);
  assert.match(check().errors.join('\n'), /Podfile checksum differs/);
}));

test('missing native assets fail', () => fixture(({ root, check }) => {
  rmSync(join(root, 'mobile/android/app/src/main/res/mipmap-mdpi/ic_launcher.png'));
  assert.match(check().errors.join('\n'), /mipmap-mdpi\/ic_launcher\.png/);
}));

test('nonopaque iOS app icons and changed asset bytes fail', () => fixture(({ root, write, check }) => {
  const path = 'mobile/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png';
  const bytes = readFileSync(join(root, path)); bytes[25] = 6; write(path, bytes);
  const errors = check().errors.join('\n');
  assert.match(errors, /opaque RGB PNG/); assert.match(errors, /manifest hash differs/);
}));

test('brand manifest checks dimensions, hashes, coverage and path boundaries', () => fixture(({ mutate, check }) => {
  mutate('mobile/tool/brand-assets.json', (text) => {
    const manifest = JSON.parse(text);
    const asset = manifest.assets.shift();
    manifest.assets[0].width = 1;
    manifest.assets[1].sha256 = '0'.repeat(64);
    manifest.assets.push({ ...asset, path: '../outside.png' });
    return JSON.stringify(manifest);
  });
  const errors = check().errors.join('\n');
  assert.match(errors, /dimensions differ/); assert.match(errors, /hash differs/); assert.match(errors, /omits native asset/); assert.match(errors, /Unsafe brand manifest path/);
}));

test('orientation locks and unbranded launch images fail', () => fixture(({ mutate, check }) => {
  mutate('mobile/android/app/src/main/AndroidManifest.xml', (text) => text.replace('<application', '<application android:screenOrientation="portrait"'));
  mutate('mobile/ios/Runner/Info.plist', (text) => text.replace('<string>UIInterfaceOrientationLandscapeLeft</string>', ''));
  mutate('mobile/ios/Runner/Base.lproj/LaunchScreen.storyboard', (text) => text.replaceAll('LaunchImage', 'Placeholder'));
  mutate('mobile/android/app/src/main/res/values-v31/styles.xml', (text) => text.replace('@mipmap/ic_launcher', '@drawable/placeholder'));
  const errors = check().errors.join('\n');
  assert.match(errors, /responsive orientations/); assert.match(errors, /retain reviewed orientations/); assert.match(errors, /168-point mark/); assert.match(errors, /static branded Android 12/);
}));

test('invalid PNG headers fail before interpreting dimensions', () => {
  assert.throws(() => pngHeader(Buffer.alloc(33)), /PNG/);
  const header = Buffer.alloc(33);
  Buffer.from('89504e470d0a1a0a', 'hex').copy(header); header.writeUInt32BE(13, 8); header.write('IHDR', 12);
  header.writeUInt32BE(168, 16); header.writeUInt32BE(168, 20); header[25] = 2;
  assert.deepEqual(pngHeader(header), { width: 168, height: 168, colorType: 2 });
  assert.equal(createHash('sha256').update(header).digest('hex').length, 64);
});

test('iOS minimums must remain aligned at the reviewed iOS 13 floor', () => fixture(({ mutate, check }) => {
  mutate('mobile/ios/Podfile', text => text.replace("platform :ios, '13.0'", "platform :ios, '12.0'"));
  mutate('mobile/ios/Flutter/AppFrameworkInfo.plist', text => text.replace('<string>13.0</string>', '<string>12.0</string>'));
  const errors = check().errors.join('\n');
  assert.match(errors, /Podfile minimum must match iOS 13\.0/);
  assert.match(errors, /Framework minimum must match iOS 13\.0/);
  assert.match(errors, /Podfile checksum differs/);
}));
