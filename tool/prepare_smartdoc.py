#!/usr/bin/env python3
"""Verify and select public development frames without using held-out documents."""
import argparse
import csv
import gzip
import hashlib
import io
import json
from pathlib import Path
import tarfile
import urllib.request

root = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser()
parser.add_argument('--split', choices=['development', 'validation'], default='development')
args = parser.parse_args()
archive = root / '.native/smartdoc-frames.tar.gz'
checksum = '3acb8be143fc86c507d90d298097cba762e91a3abf7e2d35ccd5303e13a79eae'
archive.parent.mkdir(exist_ok=True)
if not archive.exists():
    pending = archive.with_suffix('.part')
    try:
        urllib.request.urlretrieve('https://github.com/jchazalon/smartdoc15-ch1-dataset/releases/download/v2.0.0/frames.tar.gz', pending)
        pending.replace(archive)
    finally:
        pending.unlink(missing_ok=True)
with archive.open('rb') as stream:
    if hashlib.file_digest(stream, 'sha256').hexdigest() != checksum:
        raise SystemExit('SmartDoc checksum mismatch; not extracted.')
with tarfile.open(archive) as source:
    member = next(item for item in source.getmembers() if item.name == 'metadata.csv.gz')
    metadata = source.extractfile(member).read()
rows = list(csv.DictReader(io.StringIO(gzip.decompress(metadata).decode())))
groups = {}
for row in rows:
    development = int(row['model_subid']) <= 2
    if development != (args.split == 'development'):
        continue
    groups.setdefault((row['bg_name'], row['model_name']), []).append(row)
selected = []
for key, group in sorted(groups.items()):
    group.sort(key=lambda row: int(row['frame_index']))
    selected.extend(group[index] for index in sorted({len(group)//4, len(group)//2, 3*len(group)//4}))
destination = root / '.native/smartdoc' / args.split
destination.mkdir(parents=True, exist_ok=True)
wanted = {row['image_path'] for row in selected} | {'README.md', 'LICENCE', 'VERSION', 'metadata.csv.gz'}
with tarfile.open(archive) as source:
    for member in source:
        if member.name in wanted:
            source.extract(member, destination, filter='data')
(destination / 'selection.json').write_text(json.dumps({
    'source': 'SmartDoc 2015 Challenge 1 v2.0.0', 'archive_sha256': checksum,
    'split': args.split, 'selection': 'three quartile frames per clip, grouped by physical model',
    'rows': selected,
}, indent=2)+'\n')
print(json.dumps({'split': args.split, 'frames': len(selected), 'clips': len(groups),
                  'documents': len({row['model_name'] for row in selected})}))
