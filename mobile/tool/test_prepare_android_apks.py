from pathlib import Path
import os
import tempfile
import unittest
from unittest.mock import patch

import prepare_android_apks as release


class ReleaseChecks(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.apk = self.root / 'example.apk'
        self.apk.write_bytes(b'fixture')
        self.sha1 = '0bade3dc23bf0058ac8118dae4e88498d5371e75'
        for name in ['apksigner', 'aapt', 'zipalign']:
            suffix = ('.bat' if name == 'apksigner' else '.exe') if os.name == 'nt' else ''
            (self.root / (name + suffix)).touch()
        self.version = release.release_version(69, 1)
        self.manifest = "package: name='com.monova.monova_app' versionCode='%s' versionName='1.0.3'\nnative-code: 'arm64-v8a'\n" % self.version
        self.signature = 'Signer #1 certificate SHA-256 digest: ' + release.RELEASE_SHA256
        self.commands = []

    def command(self, args):
        self.commands.append(args)
        name = Path(args[0]).name
        if name.startswith('apksigner'):
            return self.signature
        if name.startswith('aapt'):
            return self.manifest
        return ''

    def verify(self):
        return release.verify_apk(self.apk, 'arm64-v8a', self.version, self.sha1, self.root, self.command)

    def test_new_codes_exceed_legacy_split_codes_and_increase_for_retries(self):
        self.assertGreater(release.release_version(69, 1), 4068)
        self.assertLess(release.release_version(69, 1), release.release_version(69, 2))
        self.assertLess(release.release_version(69, 99), release.release_version(70, 1))
        for run, attempt in [(0, 1), (69, 100), (69, 0), (22000000, 1)]:
            with self.assertRaises(ValueError):
                release.release_version(run, attempt)

    def test_verified_output_includes_hash_and_checks_16kb_alignment(self):
        result = self.verify()
        self.assertEqual(result['abi'], 'arm64-v8a')
        self.assertEqual(result['versionCode'], self.version)
        self.assertEqual(len(result['sha256']), 64)
        self.assertEqual(self.commands[-1][1:5], ['-c', '-P', '16', '4'])

    def test_changed_signer_is_rejected(self):
        self.signature = 'Signer #1 certificate SHA-256 digest: ' + 'a' * 64
        with self.assertRaisesRegex(ValueError, 'permanent release'):
            self.verify()

    def test_old_version_is_rejected(self):
        self.manifest = self.manifest.replace(str(self.version), '68')
        with self.assertRaisesRegex(ValueError, 'version code'):
            self.verify()

    def test_different_package_is_rejected(self):
        self.manifest = self.manifest.replace(release.PACKAGE, 'com.example.other')
        with self.assertRaisesRegex(ValueError, 'package ID'):
            self.verify()

    def test_emulator_or_combined_file_cannot_be_published_as_phone64(self):
        for abis in ["'x86_64'", "'arm64-v8a' 'armeabi-v7a'"]:
            self.manifest = "package: name='%s' versionCode='%s'\nnative-code: %s\n" % (release.PACKAGE, self.version, abis)
            with self.assertRaisesRegex(ValueError, 'Expected only arm64-v8a'):
                self.verify()

    def test_failed_crypto_or_alignment_command_is_not_ignored(self):
        with self.assertRaises(ValueError):
            release.verify_apk(self.apk, 'arm64-v8a', self.version, self.sha1, self.root,
                               lambda args: (_ for _ in ()).throw(ValueError('Signature verification failed')))

    def test_invalid_legacy32_prevents_publishing_any_download(self):
        source = self.root / 'source'
        source.mkdir()
        for name in ['app-arm64-v8a-release.apk', 'app-armeabi-v7a-release.apk']:
            (source / name).write_bytes(b'fixture')
        output = self.root / 'distribution'
        with patch.object(release, 'verify_apk', side_effect=[{'verified': True}, ValueError('Bad 32-bit signature')]):
            with self.assertRaises(ValueError):
                release.prepare(source, output, self.version, self.sha1, self.root)
        self.assertFalse(output.exists())

    def test_certificate_file_must_contain_a_real_sha1(self):
        self.assertEqual(release.certificate_sha1('SHA1: 0B:AD:E3:DC:23:BF:00:58:AC:81:18:DA:E4:E8:84:98:D5:37:1E:75'), self.sha1)
        with self.assertRaises(ValueError):
            release.certificate_sha1('SHA1: 1234')
        with self.assertRaisesRegex(ValueError, 'signing key changed'):
            release.certificate_sha1('SHA1: ' + 'a' * 40)

    def test_sdk_signer_prefix_variations_and_missing_sha1_are_supported(self):
        for prefix in ['Signer #1', 'Signer #1 (minSdkVersion=24, maxSdkVersion=32)']:
            self.signature = prefix + ' certificate SHA-256 digest: ' + release.RELEASE_SHA256
            self.assertTrue(self.verify()['signatureVerified'])


if __name__ == '__main__':
    unittest.main()
