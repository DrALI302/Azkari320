"""Fail the store job unless the artifact is the store build.

Checks, from the APK itself and not from the source tree:
  * every licensed adhan/reminder recording is in the artifact
  * none of his own recordings is in it
  * nothing else that plays is in it
  * the INTERNET permission is not declared

AGP 9 renames resource files on the way into the APK (res/Q8.ogg and so on),
so the files are matched by content hash, never by name.
"""
import hashlib
import pathlib
import sys
import zipfile

APK = 'build/app/outputs/flutter-apk/app-release.apk'
LICENSED = 'android/app/src/main/res/raw'
PERSONAL = 'android/app/src/personal/res/raw'
AUDIO = ('ogg', 'mp3', 'wav', 'm4a')


def digests(folder):
    out = {}
    for path in sorted(pathlib.Path(folder).glob('*')):
        if path.suffix.lstrip('.').lower() in AUDIO:
            out[hashlib.sha256(path.read_bytes()).hexdigest()] = path.name
    return out


licensed = digests(LICENSED)
personal = digests(PERSONAL) if pathlib.Path(PERSONAL).is_dir() else {}

z = zipfile.ZipFile(APK)
found = {}
for name in z.namelist():
    if name.rsplit('.', 1)[-1].lower() in AUDIO:
        found.setdefault(hashlib.sha256(z.read(name)).hexdigest(), []).append(name)

print('licensed audio in the source tree: %s' % sorted(licensed.values()))
print('audio entries in the APK: %s' % sorted(n for v in found.values() for n in v))

problems = []
for digest, name in personal.items():
    if digest in found:
        problems.append('his own recording %s is in the store build' % name)
missing = [name for digest, name in licensed.items() if digest not in found]
if missing:
    problems.append('licensed audio missing from the APK: %s' % missing)
unknown = [
    n for digest, names in found.items()
    if digest not in licensed and digest not in personal
    for n in names
]
if unknown:
    problems.append('audio with no licence on file: %s' % unknown)

manifest = z.read('AndroidManifest.xml')
for needle in (b'INTERNET', 'INTERNET'.encode('utf-16-le')):
    if needle in manifest:
        problems.append('the INTERNET permission is still declared')

if problems:
    for p in problems:
        print('FAIL:', p)
    sys.exit(1)
print('ok: %d licensed audio files, no personal recordings, no INTERNET' % len(found))
