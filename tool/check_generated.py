#!/usr/bin/env python3
"""Regenerate protocol/localizations and fail if tracked outputs were stale."""
from pathlib import Path
import subprocess

root = Path(__file__).resolve().parents[1]
paths = [root / 'packages/velin_native/lib/src/messages.g.dart',
         root / 'packages/velin_native/android/src/main/kotlin/app/velin/nativebridge/Messages.g.kt',
         root / 'packages/velin_native/ios/Classes/Messages.g.swift']
paths += list((root / 'lib/l10n').glob('*.dart'))
before = {path: path.read_bytes() if path.exists() else None for path in paths}
subprocess.run(['dart', 'run', 'pigeon', '--input', 'packages/velin_native/pigeons/messages.dart'], cwd=root, check=True)
subprocess.run(['flutter', 'gen-l10n'], cwd=root, check=True)
changed = [str(path.relative_to(root)) for path in paths if before[path] != path.read_bytes()]
if changed:
    raise SystemExit('Generated files were stale (regenerated):\n' + '\n'.join(changed))
print('Generated outputs are reproducible.')
