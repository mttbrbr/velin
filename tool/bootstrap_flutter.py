#!/usr/bin/env python3
"""Install the approved SDK into the ignored project cache, verifying SHA-256."""
from pathlib import Path
import hashlib
import platform
import shutil
import subprocess
import tarfile
import urllib.request

ROOT = Path(__file__).resolve().parents[1]
RELEASES = {
    ('Linux', 'x86_64'): ('stable/linux/flutter_linux_3.47.8-stable.tar.xz',
        'baf7dcc5a3dbba60fe863bf493a6cf203195621f7786eaa5a1bba02cd0d87dd2'),
    ('Darwin', 'arm64'): ('stable/macos/flutter_macos_arm64_3.47.8-stable.zip',
        '6114edc2dae3636cfefb7e4456a4510399ee856e324149b34dbacb509e329d05'),
    ('Darwin', 'x86_64'): ('stable/macos/flutter_macos_3.47.8-stable.zip',
        'b8a3c255a51a8c0c0943a4d5bdf9b26008c34f02febf69640c8aab413afd896f'),
}


def main():
    try:
        archive_path, checksum = RELEASES[(platform.system(), platform.machine())]
    except KeyError:
        raise SystemExit('Install Flutter 3.47.8 manually for this host.')
    cache = ROOT / '.native'
    cache.mkdir(exist_ok=True)
    target = cache / 'flutter'
    if target.exists():
        raise SystemExit(f'{target} already exists; verify with flutter --version.')
    archive = cache / Path(archive_path).name
    if not archive.exists():
        partial = archive.with_suffix('.part')
        try:
            urllib.request.urlretrieve(
                'https://storage.googleapis.com/flutter_infra_release/releases/' + archive_path, partial)
            partial.replace(archive)
        finally:
            partial.unlink(missing_ok=True)
    with archive.open('rb') as stream:
        actual = hashlib.file_digest(stream, 'sha256').hexdigest()
    if actual != checksum:
        raise SystemExit('Flutter checksum mismatch; not extracted.')
    staging = cache / 'flutter-extracting'
    staging.mkdir(exist_ok=False)
    try:
        if archive.suffix == '.zip':
            subprocess.run(['ditto', '-x', '-k', str(archive), str(staging)], check=True)
        else:
            with tarfile.open(archive) as source:
                source.extractall(staging, filter='data')
        (staging / 'flutter').replace(target)
    finally:
        shutil.rmtree(staging)
    print(target / 'bin/flutter')


if __name__ == '__main__':
    main()
