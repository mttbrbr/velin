#!/usr/bin/env python3
"""Audit a single-ABI proof APK: ELF/ZIP 16 KB alignment and bundled notices."""
import argparse
import os
from pathlib import Path
import subprocess
import tempfile
import xml.etree.ElementTree as ET
import zipfile

root = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser()
parser.add_argument('apk', type=Path)
parser.add_argument('--abi', default='arm64-v8a')
parser.add_argument('--release-manifest', type=Path)
args = parser.parse_args()
sdk = Path(os.environ.get('ANDROID_HOME', str(root / '.native/android-sdk')))
ndk = sdk / 'ndk/28.2.13676358/toolchains/llvm/prebuilt'
readelf = next(ndk.glob('*/bin/llvm-readelf'))
with tempfile.TemporaryDirectory(prefix='velin-elf-') as temporary:
    with zipfile.ZipFile(args.apk) as apk:
        libraries = [name for name in apk.namelist() if name.startswith('lib/') and name.endswith('.so')]
        abis = {name.split('/')[1] for name in libraries}
        if abis != {args.abi}:
            raise SystemExit(f'Unexpected ABI set: {abis}')
        for name in libraries:
            destination = Path(temporary) / Path(name).name
            destination.write_bytes(apk.read(name))
            output = subprocess.check_output([str(readelf), '-l', '--wide', str(destination)], text=True)
            alignments = [int(line.split()[-1], 16) for line in output.splitlines()
                          if line.strip().startswith('LOAD ')]
            if not alignments or any(value < 16384 for value in alignments):
                raise SystemExit(f'ELF alignment below 16 KB: {name}')
        for name in ['OPENCV-LICENSE.txt', 'CAROTENE-LICENSE.txt', 'ANDROID-CPUFEATURES-LICENSE.txt']:
            if f'assets/flutter_assets/third_party/{name}' not in apk.namelist():
                raise SystemExit(f'Missing native notice: {name}')
subprocess.run([str(sdk / 'build-tools/36.0.0/zipalign'), '-c', '-P', '16', '4', str(args.apk)], check=True)
if args.release_manifest:
    manifest = ET.parse(args.release_manifest).getroot()
    android = '{http://schemas.android.com/apk/res/android}'
    permissions = {value.get(android + 'name') for value in manifest.findall('uses-permission')}
    allowed = {'android.permission.CAMERA',
               manifest.get('package') + '.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION'}
    if not permissions <= allowed:
        raise SystemExit(f'Unexpected release permissions: {permissions - allowed}')
    if manifest.find('application').get(android + 'allowBackup') != 'false':
        raise SystemExit('Release backup policy is not disabled.')
print('Android ABI, ELF/ZIP 16 KB alignment and native notices passed.')
print('This audit does not substitute a 16 KB device runtime test.')
