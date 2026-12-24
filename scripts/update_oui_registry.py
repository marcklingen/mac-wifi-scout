#!/usr/bin/env python3
"""Refresh the bundled IEEE MAC vendor registry used by WiFi Scout.

Downloads the official MA-L, MA-M, and MA-S CSV registries, writes a compact
gzip TSV snapshot into the app target, and records the source URLs and dates.
"""

from __future__ import annotations

import csv
import gzip
import io
import subprocess
import sys
from datetime import datetime, timezone
from email.utils import parsedate_to_datetime
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
RESOURCE_PATH = ROOT / "WiFiScout" / "ieee-oui.tsv.gz"
SOURCE_PATH = ROOT / "WiFiScout" / "ieee-oui-SOURCE.txt"

REGISTRIES = (
    {
        "name": "MA-L",
        "bits": 24,
        "url": "https://standards-oui.ieee.org/oui/oui.csv",
        "assignment_width": 6,
    },
    {
        "name": "MA-M",
        "bits": 28,
        "url": "https://standards-oui.ieee.org/oui28/mam.csv",
        "assignment_width": 7,
    },
    {
        "name": "MA-S",
        "bits": 36,
        "url": "https://standards-oui.ieee.org/oui36/oui36.csv",
        "assignment_width": 9,
    },
)


def fetch(url: str) -> tuple[bytes, str | None]:
    header_result = subprocess.run(
        ["curl", "-fsSLI", url],
        check=True,
        capture_output=True,
        text=True,
    )
    last_modified = None
    for line in header_result.stdout.splitlines():
        if line.lower().startswith("last-modified:"):
            last_modified = line.split(":", 1)[1].strip()
    payload_result = subprocess.run(
        ["curl", "-fsSL", url],
        check=True,
        capture_output=True,
    )
    return payload_result.stdout, last_modified


def parse_csv(payload: bytes, registry: str, width: int) -> list[tuple[str, str]]:
    text = payload.decode("utf-8-sig")
    reader = csv.DictReader(io.StringIO(text))
    rows: list[tuple[str, str]] = []
    seen: dict[str, str] = {}
    for row in reader:
        assignment = (row.get("Assignment") or "").strip().upper()
        organization = " ".join((row.get("Organization Name") or "").split())
        row_registry = (row.get("Registry") or registry).strip() or registry
        if row_registry != registry:
            continue
        if len(assignment) != width or any(ch not in "0123456789ABCDEF" for ch in assignment):
            continue
        if not organization:
            continue
        seen[assignment] = organization
    rows.extend(sorted(seen.items()))
    return rows


def format_http_date(value: str | None) -> str:
    if not value:
        return "unknown"
    try:
        parsed = parsedate_to_datetime(value)
        if parsed.tzinfo is None:
            parsed = parsed.replace(tzinfo=timezone.utc)
        return parsed.astimezone(timezone.utc).strftime("%Y-%m-%d %H:%M:%S UTC")
    except (TypeError, ValueError, IndexError):
        return value


def main() -> int:
    retrieved = datetime.now(timezone.utc).strftime("%Y-%m-%d")
    sections: list[str] = [
        "# WiFi Scout IEEE vendor registry snapshot",
        "# Longest-prefix match order at lookup time: MA-S (36-bit), MA-M (28-bit), MA-L (24-bit).",
        f"# Retrieved: {retrieved}",
    ]
    source_lines = [
        "IEEE MAC Address vendor registry snapshot",
        "",
        "WiFi Scout bundles the official IEEE Registration Authority MA-L, MA-M,",
        "and MA-S assignments and matches BSSIDs longest prefix first.",
        "",
        f"Retrieved: {retrieved}",
        "",
        "Sources:",
    ]

    total = 0
    body: list[str] = []
    for registry in REGISTRIES:
        payload, last_modified = fetch(registry["url"])
        rows = parse_csv(payload, registry["name"], registry["assignment_width"])
        if not rows:
            raise SystemExit(f"no rows parsed from {registry['url']}")
        total += len(rows)
        modified = format_http_date(last_modified)
        sections.append(f"# {registry['name']} {registry['bits']}-bit: {registry['url']}")
        sections.append(f"# {registry['name']} Last-Modified: {modified}")
        sections.append(f"# {registry['name']} entries: {len(rows)}")
        source_lines.append(f"- {registry['name']} ({registry['bits']}-bit): {registry['url']}")
        source_lines.append(f"  Last-Modified: {modified}")
        source_lines.append(f"  Entries: {len(rows)}")
        for assignment, organization in rows:
            body.append(f"{registry['name']}\t{assignment}\t{organization}")

    sections.append(f"# Total entries: {total}")
    text = "\n".join(sections + body) + "\n"
    compressed = gzip.compress(text.encode("utf-8"), compresslevel=9, mtime=0)

    RESOURCE_PATH.write_bytes(compressed)
    source_lines.extend(
        [
            "",
            f"Bundled entries: {total}",
            f"Compressed resource: {RESOURCE_PATH.relative_to(ROOT)} ({len(compressed)} bytes)",
            "",
            "Refresh:",
            "  python3 scripts/update_oui_registry.py",
            "",
            "The script downloads the current IEEE CSV files and rewrites the bundled",
            "gzip snapshot plus this source note. Rebuild the app after refreshing.",
            "",
        ]
    )
    SOURCE_PATH.write_text("\n".join(source_lines), encoding="utf-8")

    print(f"Wrote {RESOURCE_PATH.relative_to(ROOT)} ({len(compressed)} bytes, {total} entries)")
    print(f"Wrote {SOURCE_PATH.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
