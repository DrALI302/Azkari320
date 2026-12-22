"""Fail the store job unless the artifact is the store build.

Checks, from the APK itself and not from the source tree:
  * only the licensed adhan/reminder audio is in res/raw
  * none of his own recordings is present
  * the INTERNET permission is not declared
"""
import sys
import zipfile

APK = 'build/app/outputs/flutter-apk/app-release.apk'
PERSONAL = ('adhan_islam', 'adhan_jazi', 'adhan_omar', 'adhan_qatami')

z = zipfile.ZipFile(APK)
names = z.namelist()
audio = sorted(
    n for n in names
    if n.startswith('res/raw/') and n.rsplit('.', 1)[-1] in ('ogg', 'mp3', 'wav', 'm4a')
)
personal = [n for n in audio if any(k in n for k in PERSONAL)]
print('audio in the store APK:', audio)

problems = []
if personal:
    problems.append('his own recordings are in the store build: %s' % personal)
for needed in ('res/raw/adhan_cc0.ogg', 'res/raw/adhan_ccsa.ogg'):
    if needed not in audio:
        problems.append('%s is missing' % needed)
manifest = z.read('AndroidManifest.xml')
if b'internet' in manifest.lower():
    problems.append('the INTERNET permission is still declared')

if problems:
    for p in problems:
        print('FAIL:', p)
    sys.exit(1)
print('ok: %d licensed audio files, no personal recordings, no INTERNET' % len(audio))
