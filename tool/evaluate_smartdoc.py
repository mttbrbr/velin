#!/usr/bin/env python3
"""Offline real-photo evaluation of the actual C++ detector; never a phone benchmark."""
import argparse
from collections import defaultdict
from datetime import datetime, timezone
import hashlib
import json
import math
from pathlib import Path
import platform
import statistics
import subprocess
import tempfile

from PIL import Image, __version__ as pillow_version

root = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser()
parser.add_argument('--split', choices=['development', 'validation'], default='development')
parser.add_argument('--output', type=Path, required=True)
parser.add_argument('--luma', action='store_true', help='Evaluate live luminance path instead of still RGB')
args = parser.parse_args()
directory = root / '.native/smartdoc' / args.split
selection = json.loads((directory / 'selection.json').read_text())
executable = root / 'build/native/bin/velin_detect_cli'
results = []
skipped = []
with tempfile.TemporaryDirectory(prefix='velin-eval-') as temporary:
    pgm = Path(temporary) / 'input.pgm'
    for row in selection['rows']:
        with Image.open(directory / row['image_path']) as image:
            width, height = image.size
            corners = [[float(row[f'{corner}_x'])/(width-1), float(row[f'{corner}_y'])/(height-1)]
                       for corner in ['tl', 'tr', 'br', 'bl']]
            if any(not math.isfinite(v) or not 0 <= v <= 1 for point in corners for v in point):
                skipped.append(row['image_path'])
                continue
            image.convert('L' if args.luma else 'RGB').save(pgm, format='PPM')
        command = [str(executable), str(pgm)] + [str(v) for point in corners for v in point]
        result = json.loads(subprocess.check_output(command, text=True))
        result.update(path=row['image_path'], background=row['bg_name'], model=row['model_name'])
        results.append(result)
if not results:
    raise SystemExit('No evaluable samples.')


def summary(values):
    return {'frames': len(values), 'detected': sum(row['detected'] for row in values),
            'iou_ge_090': sum(row['iou'] >= .9 for row in values),
            'iou_ge_085': sum(row['iou'] >= .85 for row in values),
            'mean_iou': statistics.mean(row['iou'] for row in values)}


groups = defaultdict(list)
for row in results:
    groups[row['background']].append(row)
report = {
    'date_utc': datetime.now(timezone.utc).isoformat(), 'dataset': selection['source'],
    'archive_sha256': selection['archive_sha256'], 'split': args.split,
    'input_mode': 'luminance' if args.luma else 'RGB',
    'host': {'system': platform.system(), 'machine': platform.machine(), 'pillow': pillow_version},
    'engine_cpp_sha256': hashlib.sha256((root / 'packages/velin_native/native/src/engine.cpp').read_bytes()).hexdigest(),
    'scope': 'Real photographs, desktop C++ detection only. Frames within clips are correlated. Not mobile acceptance.',
    'summary': summary(results), 'by_background': {name: summary(values) for name, values in sorted(groups.items())},
    'excluded_out_of_frame': skipped, 'results': results,
}
args.output.parent.mkdir(parents=True, exist_ok=True)
args.output.write_text(json.dumps(report, indent=2)+'\n')
print(json.dumps(report['summary'], indent=2))
