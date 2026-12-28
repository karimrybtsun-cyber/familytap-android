#!/usr/bin/env python3
"""Apply Google Services Gradle plugin to a freshly generated Flutter Android project."""
from pathlib import Path
import re
root = Path(__file__).resolve().parents[1] / "android"
settings_kts = root / "settings.gradle.kts"
settings_groovy = root / "settings.gradle"
app_kts = root / "app" / "build.gradle.kts"
app_groovy = root / "app" / "build.gradle"

def add_to_plugins(path: Path, line: str, pattern: str) -> None:
    if not path.exists():
        return
    text = path.read_text(encoding="utf-8")
    if pattern in text:
        return
    match = re.search(r"plugins\s*\{", text)
    if not match:
        raise SystemExit(f"Cannot find plugins {{}} block in {path}")
    insert_at = match.end()
    text = text[:insert_at] + "\n    " + line + text[insert_at:]
    path.write_text(text, encoding="utf-8")

settings = settings_kts if settings_kts.exists() else settings_groovy
app_build = app_kts if app_kts.exists() else app_groovy
if not settings.exists() or not app_build.exists():
    raise SystemExit("Flutter Android Gradle files not found. Run flutter create --platforms=android . first.")
if settings.suffix == ".kts":
    settings_line = 'id("com.google.gms.google-services") version "4.4.4" apply false'
    app_line = 'id("com.google.gms.google-services")'
else:
    settings_line = "id 'com.google.gms.google-services' version '4.4.4' apply false"
    app_line = "id 'com.google.gms.google-services'"
add_to_plugins(settings, settings_line, "com.google.gms.google-services")
add_to_plugins(app_build, app_line, "com.google.gms.google-services")
print("Google Services Gradle plugin configured.")
