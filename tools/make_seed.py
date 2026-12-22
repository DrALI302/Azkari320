#!/usr/bin/env python3
"""Build assets/seed/default_backup.json from the plain-text section files.

Drop a new section in seed_sections/ and this rebuilds the seed. No Dart code
change is needed.

File format (one section per file, files applied in filename order):

    #SECTION: أذكار الصباح
    3|قُلْ هُوَ اللَّهُ أَحَدٌ
    1|اللَّهُ لَا إِلَٰهَ إِلَّا هُوَ الْحَيُّ الْقَيُّومُ

Each content line is "<repeat count>|<arabic text>". The text is copied to the
backup byte for byte: no trimming of diacritics, tatweel or Arabic-Indic
numerals, and no correction of the wording.
"""

import json
import os
import sys
from datetime import datetime, timezone

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC_DIR = os.path.join(ROOT, "seed_sections")
OUT = os.path.join(ROOT, "assets", "seed", "default_backup.json")

SETTINGS = {
    "fontSize": 18.0,
    "fontWeight": "regular",
    "textAlign": "right",
    "hideCompleted": False,
    "isDark": False,
    "themeColor": "green",
    "morningReminderEnabled": False,
    "morningReminderHour": 6,
    "morningReminderMinute": 0,
    "eveningReminderEnabled": False,
    "eveningReminderHour": 17,
    "eveningReminderMinute": 0,
    "vibrationLevel": 1,
    "dailyResetEnabled": True,
}


def short_title(text):
    words = text.split()
    title = " ".join(words[:4])
    return title + "…" if len(words) > 4 else title


def main():
    if not os.path.isdir(SRC_DIR):
        sys.exit("no seed_sections/ folder next to the project")

    now = datetime.now(timezone.utc).isoformat()
    sections = []

    for name in sorted(os.listdir(SRC_DIR)):
        if not name.endswith(".txt"):
            continue
        path = os.path.join(SRC_DIR, name)
        title = None
        azkar = []
        with open(path, encoding="utf-8") as f:
            for raw in f:
                line = raw.rstrip("\n")
                if not line.strip():
                    continue
                if line.startswith("#SECTION:"):
                    title = line.split(":", 1)[1].strip()
                    continue
                if "|" not in line:
                    continue
                count_s, text = line.split("|", 1)
                text = text.strip()
                if not text:
                    continue
                count = int(count_s.strip())
                idx = len(azkar)
                azkar.append(
                    {
                        "id": "seed_%s_%d" % (os.path.splitext(name)[0], idx),
                        "title": short_title(text),
                        "text": text,
                        "repeat": count,
                        "remaining": count,
                        "isFavorite": False,
                        "lastModified": now,
                    }
                )
        if not title:
            title = os.path.splitext(name)[0]
        sections.append(
            {
                "id": "seed_section_%s" % os.path.splitext(name)[0],
                "name": title,
                "azkar": azkar,
                "lastModified": now,
            }
        )
        print("  %-22s %-18s %d azkar" % (name, title, len(azkar)))

    backup = {
        "backupVersion": 1,
        "exportedAt": now,
        "settings": SETTINGS,
        "sections": sections,
    }
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w", encoding="utf-8") as f:
        json.dump(backup, f, ensure_ascii=False, indent=2)
    total = sum(len(s["azkar"]) for s in sections)
    print("wrote %s: %d sections, %d azkar" % (OUT, len(sections), total))


if __name__ == "__main__":
    main()
