Starter data for new installs.

default_backup.json in this folder is what a fresh install starts with
(his own «أذكار الصباح» collection, 42 azkar).

To replace it: export a backup from the app (Settings > تصدير نسخة احتياطية),
rename the file to default_backup.json, drop it here, commit and push.
The next CI build picks it up - no code change needed.

Without this file the app falls back to the built-in default azkar.
