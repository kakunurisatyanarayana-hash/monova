"""Verify release APKs before publishing clearly named, per-processor downloads."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess

PACKAGE = 'com.monova.monova_app'
VERSION_FLOOR = 100000
# Public identity of the existing sideloaded release; reject accidental key replacement.
RELEASE_SHA1 = '0bade3dc23bf0058ac8118dae4e88498d5371e75'
RELEASE_SHA256 = '775b3ea016c1a59a594bf35e8a665b0564aba570207ff286c6d32da12bd68776'


def release_version(run_number, attempt):
    if run_number < 1 or not 1 <= attempt <= 99:
        raise ValueError('Invalid workflow run number or attempt')
    code = VERSION_FLOOR + run_number * 100 + attempt
    if code > 2100000000:
        raise ValueError('Release version exceeds the Android version-code limit')
    return code


def certificate_sha1(text):
    match = re.search(r'SHA1:\s*([0-9a-fA-F:]+)', text)
    if not match:
        raise ValueError('Permanent release certificate SHA-1 is missing')
    digest = match[1].replace(':', '').lower()
    if len(digest) != 40:
        raise ValueError('Invalid release certificate SHA-1')
    if digest != RELEASE_SHA1:
        raise ValueError('Release signing key changed; existing installations need a planned key migration')
    return digest


def tool(build_tools, name):
    suffix = ('.bat' if name == 'apksigner' else '.exe') if os.name == 'nt' else ''
    path = build_tools / (name + suffix)
    if not path.exists():
        raise ValueError('Missing Android build tool: ' + str(path))
    return str(path)


def run_command(command):
    result = subprocess.run(command, capture_output=True, text=True)
    if result.returncode:
        raise ValueError('APK validation failed: ' + command[0] + '\n' + result.stdout + result.stderr)
    return result.stdout


def verify_apk(path, abi, version, sha1, build_tools, run=run_command):
    if not path.is_file():
        raise ValueError('Missing APK: ' + str(path))
    if version <= VERSION_FLOOR:
        raise ValueError('Release code must exceed all historical per-ABI builds')
    signed = run([tool(build_tools, 'apksigner'), 'verify', '--verbose', '--print-certs', str(path)])
    # SDK versions differ in the signer prefix and whether SHA-1 is printed.
    # Verify the strong public certificate digest without depending on that prefix.
    signers = {value.replace(':', '').lower() for value in
               re.findall(r'certificate SHA-256 digest:\s*([0-9a-fA-F:]+)', signed, re.I)}
    if sha1 != RELEASE_SHA1 or signers != {RELEASE_SHA256}:
        raise ValueError('APK is not signed with the permanent release certificate. apksigner output:\n' + signed)
    manifest = run([tool(build_tools, 'aapt'), 'dump', 'badging', str(path)])
    package = re.search(r"^package: name='([^']+)' versionCode='(\d+)'", manifest, re.M)
    native = re.search(r'^native-code:\s*(.*)$', manifest, re.M)
    abis = re.findall(r"'([^']+)'", native[1]) if native else []
    if not package or package[1] != PACKAGE or int(package[2]) != version:
        raise ValueError('Incorrect package ID or release version code')
    if abis != [abi]:
        raise ValueError('Expected only ' + abi + '; got ' + repr(abis))
    run([tool(build_tools, 'zipalign'), '-c', '-P', '16', '4', str(path)])
    return {'package': PACKAGE, 'versionCode': version, 'abi': abi,
            'bytes': path.stat().st_size, 'sha256': hashlib.sha256(path.read_bytes()).hexdigest(),
            'signerSha1': sha1, 'signatureVerified': True, 'zipAlignment16kb': True}


def prepare(source, output, version, sha1, build_tools, emulator=False):
    targets = [('app-release.apk', 'emulator', 'MONOVA-emulator-x64.apk', 'x86_64')] if emulator else [
        ('app-arm64-v8a-release.apk', 'phone-64bit', 'MONOVA-phone-64bit.apk', 'arm64-v8a'),
        ('app-armeabi-v7a-release.apk', 'phone-32bit', 'MONOVA-phone-32bit.apk', 'armeabi-v7a'),
    ]
    verified = [verify_apk(source / original, abi, version, sha1, build_tools)
                for original, _, _, abi in targets]
    for (original, directory, name, abi), result in zip(targets, verified):
        destination = output / directory
        destination.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source / original, destination / name)
        (destination / 'apk-checks.json').write_text(json.dumps(result, indent=2), encoding='utf8')
        kind = 'Android emulator only. Do not install this x86-64 file on an ARM phone or tablet.' if emulator else (
            'For 64-bit ARM Android phones and tablets (Android 7 or later).' if abi == 'arm64-v8a' else
            'For older 32-bit ARM Android phones and tablets (Android 7 or later).')
        (destination / 'INSTALL.txt').write_text(
            'Extract the downloaded ZIP first. Install ' + name + '.\n' + kind + '\n'
            'Install one APK suitable for your device; you do not need both phone APKs.\n'
            'Updates use the permanent MONOVA signing key and a release code above older split APKs.\n'
            'If Android rejects an update, keep the installed app and back up its data before considering removal.\n'
            'Provide the phone model, Android version, installed version and installer error for diagnosis.\n',
            encoding='utf8')
        print(name + ': ' + str(result['bytes']) + ' bytes; version ' + str(version) + '; verified')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--version-for-run', type=int)
    parser.add_argument('--attempt', type=int, default=1)
    parser.add_argument('--source', type=Path, default=Path('build/app/outputs/flutter-apk'))
    parser.add_argument('--output', type=Path, default=Path('build/distribution'))
    parser.add_argument('--version', type=int)
    parser.add_argument('--certificate', type=Path)
    parser.add_argument('--build-tools', type=Path)
    parser.add_argument('--emulator', action='store_true')
    args = parser.parse_args()
    if args.version_for_run is not None:
        print(release_version(args.version_for_run, args.attempt))
        return
    if args.version is None or args.certificate is None or args.build_tools is None:
        parser.error('--version, --certificate and --build-tools are required for APK validation')
    prepare(args.source, args.output, args.version,
            certificate_sha1(args.certificate.read_text(encoding='utf8')), args.build_tools, args.emulator)


if __name__ == '__main__':
    main()
