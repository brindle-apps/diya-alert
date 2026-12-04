#!/usr/bin/env python3
"""Run after `flutter create`: turn on core library desugaring, which flutter_local_notifications needs."""
from pathlib import Path
import re
import sys

kts = Path("android/app/build.gradle.kts")
groovy = Path("android/app/build.gradle")

if kts.exists():
    s = kts.read_text()
    if "isCoreLibraryDesugaringEnabled" not in s:
        s, n = re.subn(r"(compileOptions\s*\{)", r"\1\n        isCoreLibraryDesugaringEnabled = true", s, count=1)
        if n == 0:
            sys.exit("compileOptions block not found in build.gradle.kts")
        s += '\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n'
        kts.write_text(s)
elif groovy.exists():
    s = groovy.read_text()
    if "coreLibraryDesugaringEnabled" not in s:
        s, n = re.subn(r"(compileOptions\s*\{)", r"\1\n        coreLibraryDesugaringEnabled true", s, count=1)
        if n == 0:
            sys.exit("compileOptions block not found in build.gradle")
        s += "\ndependencies {\n    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'\n}\n"
        groovy.write_text(s)
else:
    sys.exit("No android/app/build.gradle(.kts) found: did `flutter create` run?")
print("desugaring enabled")

import shutil
for d in Path("android_icons").glob("mipmap-*"):
    dest = Path("android/app/src/main/res") / d.name
    dest.mkdir(parents=True, exist_ok=True)
    shutil.copy(d / "ic_launcher.png", dest / "ic_launcher.png")
for stale in Path("android/app/src/main/res").glob("mipmap-anydpi*"):
    shutil.rmtree(stale)
for f in Path("android_icons/drawable-nodpi").glob("*.png"):
    dest = Path("android/app/src/main/res/drawable-nodpi")
    dest.mkdir(parents=True, exist_ok=True)
    shutil.copy(f, dest / f.name)
print("launcher icons and notification pictures replaced")

# --- Play Store: target Android 16 (API 36) and sign release builds with the upload key when provided ---
if kts.exists():
    s = kts.read_text()
    s = re.sub(r"targetSdk\s*=\s*flutter\.targetSdkVersion", "targetSdk = 36", s)
    if "UPLOAD_KEYSTORE_PATH" not in s:
        block = '''signingConfigs {
        create("release") {
            val ks = System.getenv("UPLOAD_KEYSTORE_PATH")
            if (ks != null) {
                storeFile = file(ks)
                storePassword = System.getenv("UPLOAD_STORE_PASSWORD")
                keyAlias = System.getenv("UPLOAD_KEY_ALIAS")
                keyPassword = System.getenv("UPLOAD_KEY_PASSWORD")
            }
        }
    }
    buildTypes {'''
        s, n = re.subn(r"buildTypes\s*\{", block, s, count=1)
        if n == 0:
            sys.exit("buildTypes block not found")
        s, n = re.subn(r'signingConfig\s*=\s*signingConfigs\.getByName\("debug"\)',
                       'signingConfig = if (System.getenv("UPLOAD_KEYSTORE_PATH") != null) signingConfigs.getByName("release") else signingConfigs.getByName("debug")', s, count=1)
        if n == 0:
            sys.exit("release signingConfig line not found")
    kts.write_text(s)
    print("target SDK 36 and release signing configured")
