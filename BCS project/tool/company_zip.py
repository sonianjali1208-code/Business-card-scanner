"""Export the Android Flutter source from a fresh directory, without local configs."""
import argparse
import json
from pathlib import Path
import re
import sqlite3
from zipfile import ZIP_DEFLATED, ZipFile

ROOT = Path(__file__).resolve().parents[1]
FILES = """
.gitignore .metadata analysis_options.yaml pubspec.yaml pubspec.lock
HANDOVER.md docs/schema.sql tool/company_zip.py
android/.gitignore android/app/build.gradle.kts android/build.gradle.kts
android/gradle.properties android/settings.gradle.kts android/key.properties.example
android/gradle/wrapper/gradle-wrapper.properties
""".split()
PATTERNS = [
    'lib/**/*.dart', 'test/**/*.dart', 'assets/images/*.png',
    'android/app/src/**/*.kt', 'android/app/src/**/*.xml',
    'android/app/src/**/*.png',
]


def export(destination):
    paths = {ROOT / name for name in FILES}
    for pattern in PATTERNS:
        paths.update(ROOT.glob(pattern))
    paths.discard(ROOT / 'lib/firebase_options.dart')
    # The wrapper is generated on demand by Flutter on fresh checkouts.
    for name in ['gradlew', 'gradlew.bat', 'gradle/wrapper/gradle-wrapper.jar']:
        path = ROOT / 'android' / name
        if path.is_file():
            paths.add(path)

    forbidden = [b'-----BEGIN ' + b'PRIVATE KEY', b'AI' + b'za', b'-----BEGIN ' + b'RSA PRIVATE KEY']
    firebase = ROOT / 'android/app/google-services.json'
    if firebase.exists():
        info = json.loads(firebase.read_text(encoding='utf-8-sig'))['project_info']
        forbidden.extend(str(info[k]).encode() for k in ('project_id', 'project_number'))
    files = {}
    for path in sorted(paths):
        if not path.resolve().is_relative_to(ROOT) or path.is_symlink():
            raise ValueError(f'Unexpected path {path.name}')
        name = path.relative_to(ROOT).as_posix()
        data = path.read_bytes()
        if any(value in data for value in forbidden) or re.search(
            rb'(?i)([a-z]:[\\/]users[\\/]|(?:^|\s)/(users|home)/[a-z0-9._-]+/|@gmail\.com\b)',
            data,
        ):
            raise ValueError(f'Review local data in {name} before exporting')
        files[name] = data
    with sqlite3.connect(':memory:') as db:
        db.executescript(files['docs/schema.sql'].decode())
        tables = {row[0] for row in db.execute("SELECT name FROM sqlite_master WHERE type='table'")}
        if tables - {'sqlite_sequence'} != {'contacts', 'scan_history', 'scan_people', 'local_profiles'}:
            raise ValueError('Check SQLite schema before export')
    files['README.md'] = files['HANDOVER.md']
    with ZipFile(destination, 'x', ZIP_DEFLATED) as archive:
        for name, data in files.items():
            archive.writestr('BusinessCardScanner/' + name, data)
    with ZipFile(destination) as archive:
        if archive.testzip() is not None:
            raise ValueError('Archive verification failed')
    print(f'Exported {len(files)} files. SQLite schema and ZIP CRC checks passed.')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('destination', type=Path, help='New ZIP filename')
    export(parser.parse_args().destination)
