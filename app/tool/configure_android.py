from pathlib import Path
import re
import xml.etree.ElementTree as ET

root = Path("android/app")
manifest = root / "src/main/AndroidManifest.xml"
ns = "http://schemas.android.com/apk/res/android"
ET.register_namespace("android", ns)
tree = ET.parse(manifest)
m = tree.getroot()
a = "{" + ns + "}"
for permission in ("android.permission.INTERNET", "android.permission.RECORD_AUDIO"):
    if not any(x.get(a + "name") == permission for x in m.findall("uses-permission")):
        ET.SubElement(m, "uses-permission", {a + "name": permission})
app = m.find("application")
if app is None:
    raise RuntimeError("Android application missing")
app.set(a + "allowBackup", "false")
app.set(a + "networkSecurityConfig", "@xml/network_security_config")
app.set(a + "usesCleartextTraffic", "false")
queries = m.find("queries")
if queries is None:
    queries = ET.SubElement(m, "queries")
if not any(x.get(a + "name") == "android.intent.action.TTS_SERVICE" for x in queries.iter("action")):
    ET.SubElement(ET.SubElement(queries, "intent"), "action", {a + "name": "android.intent.action.TTS_SERVICE"})
tree.write(manifest, encoding="utf-8", xml_declaration=True)

config = root / "src/main/res/xml/network_security_config.xml"
config.parent.mkdir(parents=True, exist_ok=True)
config.write_text("""<?xml version="1.0" encoding="utf-8"?>
<network-security-config>
  <base-config cleartextTrafficPermitted="false" />
  <domain-config cleartextTrafficPermitted="true">
    <domain includeSubdomains="false">127.0.0.1</domain>
    <domain includeSubdomains="false">localhost</domain>
    <domain includeSubdomains="false">::1</domain>
  </domain-config>
</network-security-config>
""", encoding="utf-8")
gradle = root / "build.gradle.kts"
if not gradle.exists():
    raise RuntimeError("Expected Kotlin Gradle scaffold")
source = gradle.read_text(encoding="utf-8")
source, count = re.subn(r"minSdk\s*=\s*flutter\.minSdkVersion", "minSdk = maxOf(24, flutter.minSdkVersion)", source)
if count != 1 and "minSdk = maxOf(24, flutter.minSdkVersion)" not in source:
    raise RuntimeError("Cannot verify minSdk configuration")
gradle.write_text(source, encoding="utf-8")
