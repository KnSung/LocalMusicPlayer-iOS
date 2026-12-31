#!/usr/bin/env python3
"""Patch the inherited Xcode project for offline unsigned IPA delivery."""
from pathlib import Path
import re

root = Path(__file__).resolve().parents[1]
pbx = root / "MusicApp.xcodeproj" / "project.pbxproj"
text = pbx.read_text(encoding="utf-8")

def remove_block(text: str, pattern: str) -> str:
    new, count = re.subn(pattern, "", text, flags=re.S)
    if count != 1:
        raise SystemExit(f"Expected one block for {pattern}, removed {count}")
    return new

# Remove FLACMetadataKit package dependency and build integration.
text = re.sub(r"^\s*A767CC8D2DCADD470078F44C /\* FLACMetadataKit in Frameworks \*/.*\n", "", text, flags=re.M)
text = remove_block(
    text,
    r"\s*packageProductDependencies = \(\s*A767CC8C2DCADD470078F44C /\* FLACMetadataKit \*/,\s*\);"
)
text = remove_block(
    text,
    r"\s*packageReferences = \(\s*A767CC8B2DCADD460078F44C /\* XCRemoteSwiftPackageReference \"FLACMetadataKit\" \*/,\s*\);"
)
text = remove_block(
    text,
    r"/\* Begin XCRemoteSwiftPackageReference section \*/.*?/\* End XCRemoteSwiftPackageReference section \*/\s*"
)
text = remove_block(
    text,
    r"/\* Begin XCSwiftPackageProductDependency section \*/.*?/\* End XCSwiftPackageProductDependency section \*/\s*"
)

# Deployment and identity.
text = text.replace("IPHONEOS_DEPLOYMENT_TARGET = 18.4;", "IPHONEOS_DEPLOYMENT_TARGET = 15.0;")
text = text.replace("PRODUCT_BUNDLE_IDENTIFIER = cn.caiyy.JnDay2.MusicApp;", "PRODUCT_BUNDLE_IDENTIFIER = com.local.musicplayer;")
text = text.replace("DEVELOPMENT_TEAM = Q33D2T3R27;", "DEVELOPMENT_TEAM = \"\";")
text = text.replace("CODE_SIGN_STYLE = Automatic;", "CODE_SIGN_STYLE = Manual;")
text = text.replace("GENERATE_INFOPLIST_FILE = YES;", "GENERATE_INFOPLIST_FILE = NO;")

# Unsigned archive/export settings. Insert after every CODE_SIGN_STYLE line.
text = re.sub(
    r"(\s*CODE_SIGN_STYLE = Manual;\n)",
    r"\1\t\t\t\tCODE_SIGN_IDENTITY = \"\";\n"
    r"\t\t\t\tCODE_SIGNING_ALLOWED = NO;\n"
    r"\t\t\t\tCODE_SIGNING_REQUIRED = NO;\n",
    text,
    count=0,
)

# Ensure app target has explicit deployment target even if project-level inheritance changes.
text = re.sub(
    r"(A767CC672DCAA5880078F44C /\* Debug \*/ = \{\n\s*isa = XCBuildConfiguration;\n\s*buildSettings = \{\n)",
    r"\1\t\t\t\tIPHONEOS_DEPLOYMENT_TARGET = 15.0;\n",
    text,
)
text = re.sub(
    r"(A767CC682DCAA5880078F44C /\* Release \*/ = \{\n\s*isa = XCBuildConfiguration;\n\s*buildSettings = \{\n)",
    r"\1\t\t\t\tIPHONEOS_DEPLOYMENT_TARGET = 15.0;\n",
    text,
)

pbx.write_text(text, encoding="utf-8")
print(f"Patched {pbx}")
print(f"FLAC references remaining: {text.count('FLACMetadataKit')}")
print(f"Bundle ID occurrences: {text.count('com.local.musicplayer')}")
print(f"iOS 15 occurrences: {text.count('IPHONEOS_DEPLOYMENT_TARGET = 15.0;')}")
