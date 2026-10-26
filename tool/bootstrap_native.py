#!/usr/bin/env python3
"""Fetch the pinned core source, verify before extracting, never trust tar paths."""
from pathlib import Path
import hashlib
import shutil
import tarfile
import urllib.request

ROOT = Path(__file__).resolve().parents[1]
VERSION = '4.14.0'
SHA256 = 'ee8fb9b30eb60850431b4656447080e3737b56e45719c92b67f245950609f86e'


def main():
    cache = ROOT / '.native'
    cache.mkdir(exist_ok=True)
    destination = cache / f'opencv-{VERSION}'
    if destination.exists():
        raise SystemExit(f'{destination} already exists; remove explicitly to refetch.')
    archive = cache / f'opencv-{VERSION}.tar.gz'
    if not archive.exists():
        pending = archive.with_suffix('.part')
        try:
            urllib.request.urlretrieve(
                f'https://github.com/opencv/opencv/archive/refs/tags/{VERSION}.tar.gz', pending)
            pending.replace(archive)
        finally:
            pending.unlink(missing_ok=True)
    with archive.open('rb') as stream:
        digest = hashlib.file_digest(stream, 'sha256').hexdigest()
    if digest != SHA256:
        raise SystemExit('OpenCV checksum mismatch; archive not extracted.')
    staging = cache / 'extracting'
    staging.mkdir(exist_ok=False)
    try:
        with tarfile.open(archive) as source:
            source.extractall(staging, filter='data')
        (staging / f'opencv-{VERSION}').replace(destination)
    finally:
        shutil.rmtree(staging)
    print(destination)


if __name__ == '__main__':
    main()
