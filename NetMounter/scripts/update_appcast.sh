#!/bin/bash
# Generates/updates docs/appcast.xml with a signed entry for the new release.
#
# Usage: update_appcast.sh <version> <dmg-path> <sign_update-binary>
set -euo pipefail

VERSION="$1"
DMG="$2"
SIGN_UPDATE="$3"
REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
APPCAST="$REPO_ROOT/docs/appcast.xml"

SIG_LINE="$("$SIGN_UPDATE" "$DMG")"
SPARKLE_SIG="$(printf '%s' "$SIG_LINE" | sed -n 's/.*sparkle:edSignature="\([^"]*\)".*/\1/p')"
if [ -z "$SPARKLE_SIG" ]; then
    echo "Could not parse sparkle:edSignature from: $SIG_LINE" >&2
    exit 1
fi
LENGTH="$(/usr/bin/stat -f%z "$DMG")"
PUB_DATE="$(date -u '+%a, %d %b %Y %H:%M:%S +0000')"

python3 - "$APPCAST" "$VERSION" "$SPARKLE_SIG" "$LENGTH" "$PUB_DATE" <<'PY'
import pathlib, re, sys

path = pathlib.Path(sys.argv[1])
version, sig, length, pubdate = sys.argv[2:6]

item = f"""    <item>
      <title>NetMounter {version}</title>
      <pubDate>{pubdate}</pubDate>
      <sparkle:releaseNotesLink>https://github.com/jasine/net-mounter/releases/tag/v{version}</sparkle:releaseNotesLink>
      <enclosure
        url="https://github.com/jasine/net-mounter/releases/download/v{version}/NetMounter.dmg"
        sparkle:version="{version}"
        sparkle:shortVersionString="{version}"
        sparkle:edSignature="{sig}"
        length="{length}"
        type="application/octet-stream"/>
      <sparkle:minimumSystemVersion>14.0</sparkle:minimumSystemVersion>
    </item>
"""

if not path.exists():
    path.write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<rss xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle"'
        ' xmlns:dc="http://purl.org/dc/elements/1.1/" version="2.0">\n'
        '  <channel>\n'
        '    <title>NetMounter</title>\n'
        '    <link>https://jasine.github.io/net-mounter/appcast.xml</link>\n'
        '    <description>NetMounter updates</description>\n'
        '    <language>en</language>\n'
        '  </channel>\n'
        '</rss>\n'
    )

text = path.read_text()
marker = f"/releases/tag/v{version}"
if marker in text:
    pattern = re.compile(r"    <item>.*?</item>\n", re.S)
    for match in pattern.finditer(text):
        if marker in match.group(0):
            text = text[: match.start()] + item + text[match.end():]
            break
else:
    text = text.replace("  </channel>\n</rss>", item + "  </channel>\n</rss>")
path.write_text(text)
print(f"appcast updated: {path}")
PY
