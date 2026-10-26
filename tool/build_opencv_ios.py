#!/usr/bin/env python3
"""Build only core/imgproc for iOS; requires macOS/Xcode and verified source."""
from pathlib import Path
import platform
import subprocess
import sys

root = Path(__file__).resolve().parents[1]
if platform.system() != 'Darwin':
    raise SystemExit('iOS native builds require macOS and Xcode.')
source = root / '.native/opencv-4.14.0'
if not source.exists():
    raise SystemExit('Run python3 tool/bootstrap_native.py first.')
destination = root / 'packages/velin_native/ios/Frameworks'
destination.mkdir(exist_ok=True)
excluded = [path.name for path in (source / 'modules').iterdir()
            if path.is_dir() and path.name not in ('core', 'imgproc')]
command = [sys.executable, str(source / 'platforms/apple/build_xcframework.py'),
           '--out', str(destination), '--opencv', str(source),
           '--iphoneos_archs', 'arm64', '--iphonesimulator_archs', platform.machine(),
           '--build_only_specified_archs', '--disable-swift', '--iphoneos_deployment_target', '17.0']
for module in excluded + ['objc']:
    command += ['--without', module]
for feature in ['IPP', 'OPENCL', 'ITT', 'TBB', 'OPENMP', 'LAPACK', 'EIGEN']:
    command += ['--disable', feature]
subprocess.run(command, check=True)
