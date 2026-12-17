// Static native configuration guards; builds/device tests remain separate.
import { createHash } from 'node:crypto';
import { execFileSync } from 'node:child_process';
import { existsSync, readFileSync } from 'node:fs';
import { basename, join, resolve } from 'node:path';
import { pathToFileURL } from 'node:url';

export const gradleWrapperSha256 = '0336f591bc0ec9aa0c9988929b93ecc916b3c1d52aed202c7381db144aa0ef15';
export const gradleDistributionSha256 = 'bb09982fdf52718e4c7b25023d10df6d35a5fff969860bdf5a5bd27a3ab27a9e';

export function pngHeader(bytes) {
  if (bytes.length < 33 || bytes.subarray(0, 8).toString('hex') !== '89504e470d0a1a0a'
      || bytes.readUInt32BE(8) !== 13 || bytes.subarray(12, 16).toString() !== 'IHDR') {
    throw new Error('Expected a PNG with an IHDR header');
  }
  return { width: bytes.readUInt32BE(16), height: bytes.readUInt32BE(20), colorType: bytes[25] };
}

export function checkNativeConfig({ root = process.cwd(), candidatePaths } = {}) {
  root = resolve(root);
  const errors = [];
  const nativeBrandPaths = new Set();
  const require = (condition, message) => { if (!condition) errors.push(message); };
  const read = (path) => {
    try { return readFileSync(join(root, path), 'utf8'); }
    catch { errors.push(`Missing native source: ${path}`); return ''; }
  };
  const png = (path, size, opaque = false) => {
    nativeBrandPaths.add(path.slice('mobile/'.length));
    try {
      const header = pngHeader(readFileSync(join(root, path)));
      require(header.width === size && header.height === size, `${path} must be ${size}x${size}`);
      require(!opaque || header.colorType === 2, `${path} must use opaque RGB PNG (color type 2)`);
    } catch (error) { errors.push(`${path}: ${error.message}`); }
  };
  for (const path of ['mobile/android/gradlew', 'mobile/android/gradlew.bat', 'mobile/android/settings.gradle',
    'mobile/ios/Runner.xcodeproj/project.pbxproj', 'mobile/ios/Runner.xcworkspace/contents.xcworkspacedata',
    'mobile/ios/Flutter/Debug.xcconfig', 'mobile/ios/Flutter/Release.xcconfig']) read(path);
  const gradle = read('mobile/android/app/build.gradle');
  const settings = read('mobile/android/settings.gradle');
  require(/id "com\.android\.application" version "8\.1\.0"/.test(settings)
    && /id "org\.jetbrains\.kotlin\.android" version "1\.8\.22"/.test(settings), 'Android build plugins must retain reviewed AGP 8.1.0 / Kotlin 1.8.22');
  require(/namespace\s*(?:=\s*)?["']com\.fidelkids\.app["']/.test(gradle), 'Android namespace must be com.fidelkids.app');
  require(/applicationId\s*(?:=\s*)?["']com\.fidelkids\.app["']/.test(gradle), 'Android applicationId must be com.fidelkids.app');
  require(/minSdk\s*(?:=\s*)?21\b/.test(gradle), 'Android minimum SDK must be 21');
  require(/compileSdk\s*(?:=\s*)?flutter\.compileSdkVersion/.test(gradle)
    && /targetSdk\s*(?:=\s*)?flutter\.targetSdkVersion/.test(gradle), 'Android compile/target SDK must follow pinned Flutter');
  require(!/signingConfig\s*(?:=\s*)?signingConfigs\.debug/.test(gradle), 'Release must not reuse Android debug signing');
  require(/package com\.fidelkids\.app\b/.test(read('mobile/android/app/src/main/kotlin/com/fidelkids/app/MainActivity.kt')), 'MainActivity package must match the approved ID');
  const android = read('mobile/android/app/src/main/AndroidManifest.xml');
  const application = android.replace(/<!--[\s\S]*?-->/g, '').match(/<application\b[^>]*>/)?.[0] ?? '';
  const backupAttributes = [...application.matchAll(/\bandroid:allowBackup\s*=\s*(["'])(.*?)\1/g)];
  require(backupAttributes.length === 1 && backupAttributes[0][2] === 'true', 'Android application must explicitly allow OS-managed backups');
  require(!/\bandroid:(?:backupAgent|fullBackupContent|dataExtractionRules)\s*=/.test(application), 'Android must retain standard OS-managed backup rules without custom overrides');
  require(/android:label="Fidel Kids"/.test(android), 'Android display name must be Fidel Kids');
  require(/android:icon="@mipmap\/ic_launcher"/.test(android), 'Android must reference the branded launcher');
  require(!/android:screenOrientation\s*=/.test(android), 'Android must preserve responsive orientations');
  require(/android:configChanges="[^"]*orientation[^"]*"/.test(android), 'Android must handle orientation changes');
  require(!/android\.permission\.INTERNET/.test(android), 'Production Android manifest must not introduce Internet permission');
  const wrapper = read('mobile/android/gradle/wrapper/gradle-wrapper.properties');
  require(/distributionUrl=https\\:\/\/services\.gradle\.org\/distributions\/gradle-8\.3-all\.zip/.test(wrapper), 'Gradle distribution must remain 8.3-all');
  require(wrapper.includes(`distributionSha256Sum=${gradleDistributionSha256}`), 'Gradle distribution SHA-256 must match the reviewed official checksum');
  const jarPath = join(root, 'mobile/android/gradle/wrapper/gradle-wrapper.jar');
  const jarHash = existsSync(jarPath) ? createHash('sha256').update(readFileSync(jarPath)).digest('hex') : null;
  require(jarHash === gradleWrapperSha256, 'Gradle wrapper JAR must match the reviewed official 8.3 checksum');
  for (const [index, density] of ['mdpi', 'hdpi', 'xhdpi', 'xxhdpi', 'xxxhdpi'].entries()) {
    png(`mobile/android/app/src/main/res/mipmap-${density}/ic_launcher.png`, [48, 72, 96, 144, 192][index]);
    png(`mobile/android/app/src/main/res/drawable-${density}/fidel_splash.png`, [144, 216, 288, 432, 576][index]);
  }
  png('mobile/android/app/src/main/res/drawable-nodpi/ic_launcher_foreground.png', 432);
  require(/@drawable\/ic_launcher_foreground/.test(read('mobile/android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml')), 'Adaptive icon must reference the branded foreground');
  for (const path of ['drawable/launch_background.xml', 'drawable-v21/launch_background.xml']) {
    require(/@drawable\/fidel_splash/.test(read(`mobile/android/app/src/main/res/${path}`)), `${path} must reference Fidel splash art`);
  }
  const colors = read('mobile/android/app/src/main/res/values/colors.xml');
  require(/<color name="fidel_background">#F6FBFF<\/color>/.test(colors)
    && /<color name="fidel_primary">#5B45C8<\/color>/.test(colors), 'Android launch palette must match the reviewed Fidel colors');
  for (const path of ['values-v31/styles.xml', 'values-night-v31/styles.xml']) {
    const theme = read(`mobile/android/app/src/main/res/${path}`);
    require(/name="android:windowSplashScreenBackground">@color\/fidel_background<\/item>/.test(theme)
      && /name="android:windowSplashScreenAnimatedIcon">@mipmap\/ic_launcher<\/item>/.test(theme)
      && /name="android:windowSplashScreenAnimationDuration">0<\/item>/.test(theme), `${path} must preserve the static branded Android 12 launch surface`);
  }
  const info = read('mobile/ios/Runner/Info.plist');
  require(/<key>CFBundleDisplayName<\/key>\s*<string>Fidel Kids<\/string>/.test(info), 'iOS display name must be Fidel Kids');
  require(/<key>CFBundleIdentifier<\/key>\s*<string>\$\(PRODUCT_BUNDLE_IDENTIFIER\)<\/string>/.test(info), 'iOS bundle ID must use project configuration');
  require(/<key>UILaunchStoryboardName<\/key>\s*<string>LaunchScreen<\/string>/.test(info), 'iOS must use the reviewed launch storyboard');
  for (const [key, orientations] of [
    ['UISupportedInterfaceOrientations', ['Portrait', 'LandscapeLeft', 'LandscapeRight']],
    ['UISupportedInterfaceOrientations~ipad', ['Portrait', 'PortraitUpsideDown', 'LandscapeLeft', 'LandscapeRight']],
  ]) {
    const array = info.match(new RegExp(`<key>${key}<\\/key>\\s*<array>([\\s\\S]*?)<\\/array>`))?.[1] ?? '';
    const actual = [...array.matchAll(/<string>UIInterfaceOrientation([^<]+)<\/string>/g)].map((match) => match[1]).sort();
    require(JSON.stringify(actual) === JSON.stringify([...orientations].sort()), `iOS ${key} must retain reviewed orientations`);
  }
  const project = read('mobile/ios/Runner.xcodeproj/project.pbxproj');
  const identifiers = [...project.matchAll(/PRODUCT_BUNDLE_IDENTIFIER\s*=\s*([^;]+);/g)].map((match) => match[1].replaceAll('"', ''));
  require(identifiers.length === 6 && identifiers.filter((id) => id === 'com.fidelkids.app').length === 3
    && identifiers.filter((id) => id === 'com.fidelkids.app.RunnerTests').length === 3, 'All iOS configurations must use approved app/test IDs');
  const minimums = [...project.matchAll(/IPHONEOS_DEPLOYMENT_TARGET\s*=\s*([^;]+);/g)].map((match) => match[1]);
  require(minimums.length >= 3 && minimums.every((version) => version === '12.0'), 'iOS deployment targets must be 12.0');
  require(!/DEVELOPMENT_TEAM\s*=\s*[^;\s]+/.test(project) && !/PROVISIONING_PROFILE(?:_SPECIFIER)?\s*=\s*[^;\s]+/.test(project), 'Do not commit signing identities or provisioning profiles');
  const podFile = read('mobile/ios/Podfile');
  require(/platform :ios, '12\.0'/.test(podFile), 'Podfile minimum must match iOS 12.0');
  const podLock = read('mobile/ios/Podfile.lock');
  require(/^COCOAPODS: 1\.17\.0\s*$/m.test(podLock), 'CocoaPods lock must use the reviewed 1.17.0 producer');
  require(/^PODFILE CHECKSUM: [a-f0-9]{40}\s*$/m.test(podLock), 'CocoaPods lock must contain its resolved Podfile checksum');
  require(podLock.match(/^PODFILE CHECKSUM: ([a-f0-9]{40})\s*$/m)?.[1]
    === createHash('sha1').update(podFile).digest('hex'), 'CocoaPods lock Podfile checksum differs from the reviewed source');
  const podPaths = [...podLock.matchAll(/^\s+:path:\s*(.+?)\s*$/gm)]
    .map((match) => match[1].replace(/^(["'])(.*)\1$/, '$2'));
  require(podPaths.every((path) => !/^(?:\/|[A-Za-z]:|~)/.test(path)
    && !path.includes('\\') && !path.split('/').includes('..')), 'CocoaPods sources must use portable project-relative paths');
  require(/<key>MinimumOSVersion<\/key>\s*<string>12\.0<\/string>/.test(read('mobile/ios/Flutter/AppFrameworkInfo.plist')), 'Framework minimum must match iOS 12.0');
  const storyboard = read('mobile/ios/Runner/Base.lproj/LaunchScreen.storyboard');
  require(/image="LaunchImage"/.test(storyboard) && /name="LaunchImage" width="168" height="168"/.test(storyboard), 'iOS launch image must be the centered 168-point mark');
  require(/<color key="backgroundColor" red="0\.9647058824" green="0\.9843137255" blue="1" alpha="1"/.test(storyboard), 'iOS launch palette must match Fidel sky background');
  let icons;
  try { icons = JSON.parse(read('mobile/ios/Runner/Assets.xcassets/AppIcon.appiconset/Contents.json')).images; }
  catch { errors.push('iOS AppIcon Contents.json must be valid JSON'); }
  require(Array.isArray(icons) && icons.length === 19, 'iOS must retain all 19 reviewed icon slots');
  for (const icon of Array.isArray(icons) ? icons : []) {
    const [width, height] = String(icon.size).split('x').map(Number);
    const scale = Number(String(icon.scale).replace('x', ''));
    if (!icon.filename || basename(icon.filename) !== icon.filename || width !== height || !Number.isInteger(width * scale)) {
      errors.push('Invalid iOS icon slot'); continue;
    }
    png(`mobile/ios/Runner/Assets.xcassets/AppIcon.appiconset/${icon.filename}`, width * scale, true);
  }
  for (const [filename, size] of [['LaunchImage.png', 168], ['LaunchImage@2x.png', 336], ['LaunchImage@3x.png', 504]]) {
    png(`mobile/ios/Runner/Assets.xcassets/LaunchImage.imageset/${filename}`, size);
  }
  try {
    const manifest = JSON.parse(read('mobile/tool/brand-assets.json'));
    require(manifest.schemaVersion === 1 && Array.isArray(manifest.assets), 'Brand asset manifest must use schema 1');
    const seen = new Set();
    for (const asset of manifest.assets ?? []) {
      if (typeof asset.path !== 'string' || !/^(android|ios|web)\//.test(asset.path)
          || /[\\:%?#]/.test(asset.path) || asset.path.split('/').some((part) => !part || part === '.' || part === '..')) {
        errors.push('Unsafe brand manifest path'); continue;
      }
      require(!seen.has(asset.path), `Duplicate brand asset: ${asset.path}`);
      seen.add(asset.path);
      const bytes = readFileSync(join(root, 'mobile', asset.path));
      const header = pngHeader(bytes);
      require(header.width === asset.width && header.height === asset.height, `Brand manifest dimensions differ: ${asset.path}`);
      require(createHash('sha256').update(bytes).digest('hex') === asset.sha256, `Brand manifest hash differs: ${asset.path}`);
      require(typeof asset.opaque === 'boolean', `Brand manifest opacity missing: ${asset.path}`);
      require(!asset.opaque || header.colorType === 2, `Opaque brand asset must use RGB PNG: ${asset.path}`);
    }
    for (const path of nativeBrandPaths) require(seen.has(path), `Brand manifest omits native asset: ${path}`);
  } catch (error) { errors.push(`Brand asset manifest: ${error.message}`); }
  candidatePaths ??= execFileSync('git', ['ls-files', '--cached', '--others', '--exclude-standard', '--', 'mobile/android', 'mobile/ios'], { cwd: root, encoding: 'utf8' }).trim().split(/\r?\n/).filter(Boolean);
  for (const path of candidatePaths) {
    const normalized = path.replaceAll('\\', '/');
    require(!/(?:^|\/)(?:local\.properties|key\.properties|Generated\.xcconfig|flutter_export_environment\.sh|[^/]+\.iml|[^/]+\.(?:jks|keystore|p12|mobileprovision|xcuserstate))$|\/(?:Pods|build|\.gradle|\.symlinks|xcuserdata)\//.test(normalized), `Do not commit generated/private native files: ${normalized}`);
    if (!/\.(?:gradle|properties|xml|plist|pbxproj|xcconfig|kt|swift|sh)$/.test(normalized)) continue;
    const source = read(path);
    require(!/(?:[A-Za-z]:[\\/](?:Users|fidel)[\\/]|\/Users\/[^/\s]+\/|\/home\/[^/\s]+\/)/.test(source), `Machine-specific path in ${normalized}`);
    require(!/-----BEGIN [^-]*PRIVATE KEY-----|(?:storePassword|keyPassword)\s*(?:=|\s)["'][^"']+["']/.test(source), `Signing secret in ${normalized}`);
  }
  return { errors, checkedNativeFiles: candidatePaths.length, gradleWrapperSha256: jarHash };
}

if (process.argv[1] && import.meta.url === pathToFileURL(resolve(process.argv[1])).href) {
  const argument = process.argv[2];
  if (process.argv.length > 3 || (argument && !argument.startsWith('--root='))) throw new Error('Usage: node tool/check-native-config.mjs [--root=directory]');
  const result = checkNativeConfig({ root: argument?.slice('--root='.length) });
  for (const error of result.errors) console.error(error);
  if (result.errors.length) process.exitCode = 1;
  else console.log(`Native configuration checks passed (${result.checkedNativeFiles} files; wrapper SHA-256 ${result.gradleWrapperSha256}).`);
}
