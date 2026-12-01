// Keep app-specific Android sources outside the ignored Tauri gen directory.
import { copyFileSync, existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { dirname, join, resolve } from "node:path";
if (process.argv.includes("--android") || process.env.TAURI_ENV_PLATFORM === "android") {
  const root = resolve(dirname(fileURLToPath(import.meta.url)), "..");
  const android = join(root, "src-tauri/gen/android/app/src/main");
  const manifestPath = join(android, "AndroidManifest.xml");
  if (!existsSync(manifestPath)) throw new Error("Run tauri android init before building Android.");
  const target = join(android, "java/com/yeonsik/note");
  mkdirSync(target, { recursive: true });
  copyFileSync(join(root, "src-tauri/android/DeadlineAlarmPlugin.kt"), join(target, "DeadlineAlarmPlugin.kt"));
  copyFileSync(join(root, "src-tauri/android/CredentialContext.kt"), join(target, "CredentialContext.kt"));
  const activityFile = join(target, "MainActivity.kt");
  const activity = readFileSync(activityFile, "utf8");
  const initialize = "CredentialContext.initialize(applicationContext)";
  if (!activity.includes(initialize)) {
    const updated = activity.replace(/(override fun onCreate\(savedInstanceState: Bundle\?\)\s*\{)/, `$1\n    ${initialize}`);
    if (updated === activity) throw new Error("MainActivity does not contain the expected Tauri onCreate entry point.");
    writeFileSync(activityFile, updated);
  }
  let manifest = readFileSync(manifestPath, "utf8");
  if (!manifest.includes("android.permission.SCHEDULE_EXACT_ALARM")) {
    manifest = manifest.replace(/(<manifest\b[^>]*>)/, '$1\n    <uses-permission android:name="android.permission.SCHEDULE_EXACT_ALARM" />');
    if (!manifest.includes("android.permission.SCHEDULE_EXACT_ALARM")) throw new Error("Android manifest could not be prepared.");
    writeFileSync(manifestPath, manifest);
  }
}
