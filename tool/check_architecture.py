#!/usr/bin/env python3
"""Enforce the approved import boundaries without a custom analyzer plugin."""
from pathlib import Path
import re

root = Path(__file__).resolve().parents[1]
violations = []
for source in (root / 'lib').rglob('*.dart'):
    if source.name.endswith('.g.dart') or 'l10n' in source.parts:
        continue
    relative = source.relative_to(root / 'lib')
    for uri in re.findall(r"(?:import|export)\s+['\"]([^'\"]+)['\"]", source.read_text()):
        if relative.parts[0] == 'domain':
            if uri.startswith('package:') or uri in ('dart:io', 'dart:ui', 'dart:ffi'):
                violations.append(f'{relative}: forbidden domain dependency {uri}')
        target = None
        if uri.startswith('package:velin/'):
            target = uri[len('package:velin/'):]
        elif not uri.startswith(('dart:', 'package:')):
            resolved = (source.parent / uri).resolve()
            if resolved.is_relative_to(root / 'lib'):
                target = str(resolved.relative_to(root / 'lib'))
        if target:
            if relative.parts[0] in ('features', 'application', 'design_system') and target.startswith('infrastructure/'):
                violations.append(f'{relative}: infrastructure must be injected ({uri})')
            if relative.parts[0] == 'features' and target.startswith('features/') and target.split('/')[1] != relative.parts[1]:
                violations.append(f'{relative}: cross-feature dependency {uri}')
            if relative.parts[0] == 'domain' and not target.startswith('domain/'):
                violations.append(f'{relative}: domain imports an outer layer ({uri})')
if violations:
    raise SystemExit('\n'.join(violations))
print('Architecture boundaries passed.')
