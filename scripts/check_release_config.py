#!/usr/bin/env python3
"""WAQAR release-configuration check (Phase 08; stdlib only; runs on Windows, macOS and Linux).

Reads configuration only. It never reads, prints or needs a secret value, never signs,
builds or uploads anything, and it does not prove that Apple registrations exist.

Checks, failing with a non-zero exit code on any violation:
  1. Identifiers agree: project.yml, entitlements, WaqarWidgetStorage.appGroup; the widget ID
     is prefixed by the app ID; Push Notifications (production) on the app only, for the reply
     notification (D184); nothing else.
  2. Privacy manifests: both parse, declare no tracking, no tracking domains, no collected
     data, only allowed reason codes, and every required-reason API category found in the
     sources each target links (WAQAR code only; the remote Adhan package is not scanned).
  3. project.yml copies both manifests as resources.
  4. Info.plist: location usage strings present, background modes only «audio» (D63) and «location» for Umrah (D228), no tracking prompt,
     ITSAppUsesNonExemptEncryption = NO (owner decision X9), portrait only with
     UIRequiresFullScreen (owner decision D13).
  5. No credential files tracked or anywhere in Git history; .gitignore covers them.
  6. Ordinary CI never signs or uploads. Exceptions are strictly guarded: `testflight.yml`
     (manual signed archive, no Apple upload), `signing-diagnostic.yml` (manual certificate check),
     and `first-testflight-upload.yml` / `qibla-testflight-upload.yml` / `home-ufuq-testflight-upload.yml` /
     `testflight-5-1-upload.yml` / `testflight-6-1-upload.yml` / `testflight-7-1-upload.yml` /
     `testflight-8-1-upload.yml` / `testflight-9-1-upload.yml` / `testflight-10-1-upload.yml` /
     `testflight-13-1-upload.yml` / `testflight-14-1-upload.yml` / `testflight-15-1-upload.yml` /
     `testflight-16-1-upload.yml`
     (all manual, explicit confirmation, pinned signed IPA).

Optional --github: lists repository and `testflight` environment secret NAMES (never values)
and variable names, using GITHUB_TOKEN / GH_TOKEN from the environment or `gh auth token`.
The token is used only in an Authorization header and is never printed.

Usage:  python -X utf8 scripts/check_release_config.py [--github]
"""
from __future__ import annotations

import json
import os
import plistlib
import re
import subprocess
import sys
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
STARTER = ROOT / 'progressive/phase-08/WaqarXcodeStarter'
PRESENTATION = ROOT / 'progressive/phase-08/WaqarPresentationCore/Sources'
REPO = 'saud-ux/waqar'
APP_ID = 'com.saudux.waqar'
WIDGET_ID = 'com.saudux.waqar.widgets'
APP_GROUP = 'group.com.saudux.waqar'
TEAM_ID = 'N2KXQ7MVY3'  # Apple Developer Team ID (not a secret)

# Reasons WAQAR may declare (Apple, NSPrivacyAccessedAPITypeReasons):
#   CA92.1 user defaults only the app itself can access; 1C8F.1 user defaults shared in the App Group;
#   C617.1 metadata of files inside the app, App Group or CloudKit container.
ALLOWED_REASONS = {
    'NSPrivacyAccessedAPICategoryUserDefaults': {'CA92.1', '1C8F.1'},
    'NSPrivacyAccessedAPICategoryFileTimestamp': {'C617.1'},
}
REQUIRED_REASONS = {
    'App/PrivacyInfo.xcprivacy': {'NSPrivacyAccessedAPICategoryUserDefaults': {'CA92.1', '1C8F.1'}},
    'Widgets/PrivacyInfo.xcprivacy': {'NSPrivacyAccessedAPICategoryUserDefaults': {'1C8F.1'}},
}
# Source patterns for Apple's required-reason API categories.
API_PATTERNS = {
    'NSPrivacyAccessedAPICategoryUserDefaults': r'\bUserDefaults\b|@AppStorage\b|\bNSUserDefaults\b',
    'NSPrivacyAccessedAPICategoryFileTimestamp': r'attributesOfItem|\bcreationDate\b|\bmodificationDate\b|'
                                                 r'contentModificationDateKey|creationDateKey|getattrlist|\b[fl]?stat\(',
    'NSPrivacyAccessedAPICategorySystemBootTime': r'systemUptime|mach_absolute_time',
    'NSPrivacyAccessedAPICategoryDiskSpace': r'volumeAvailableCapacity|volumeTotalCapacity|systemFreeSize|\bstatfs\(',
    'NSPrivacyAccessedAPICategoryActiveKeyboards': r'activeInputModes',
}
# Swift sources linked into each shipped bundle (tests excluded).
APP_SOURCES = [STARTER / 'App', PRESENTATION] + [ROOT / f'progressive/phase-0{n}/Sources' for n in (2, 3, 4, 5, 6, 7)]
WIDGET_SOURCES = [STARTER / 'Widgets', PRESENTATION]
CREDENTIAL_SUFFIXES = ('.p8', '.p12', '.pfx', '.cer', '.certsigningrequest', '.mobileprovision',
                       '.provisionprofile', '.keychain', '.keychain-db', '.pem', '.key')
FORBIDDEN_STEPS = re.compile(r'xcodebuild\s+archive|-exportArchive|\baltool\b|iTMSTransporter|notarytool|'
                             r'upload-app|fastlane|\bpilot\b|security\s+import|apple-actions/', re.I)
UPLOAD_STEPS = re.compile(r'\baltool\b|iTMSTransporter|notarytool|upload-app|upload-testflight|fastlane|\bpilot\b|'
                          r'apple-actions/', re.I)
SIGNING_WORKFLOW = '.github/workflows/testflight.yml'
OWNER_IPHONE_WORKFLOW = '.github/workflows/owner-iphone.yml'
DIAGNOSTIC_WORKFLOW = '.github/workflows/signing-diagnostic.yml'
UPLOAD_WORKFLOW = '.github/workflows/first-testflight-upload.yml'
QIBLA_UPLOAD_WORKFLOW = '.github/workflows/qibla-testflight-upload.yml'
HOME_UFUQ_UPLOAD_WORKFLOW = '.github/workflows/home-ufuq-testflight-upload.yml'
BUILD_5_1_UPLOAD_WORKFLOW = '.github/workflows/testflight-5-1-upload.yml'
BUILD_6_1_UPLOAD_WORKFLOW = '.github/workflows/testflight-6-1-upload.yml'
BUILD_7_1_UPLOAD_WORKFLOW = '.github/workflows/testflight-7-1-upload.yml'
BUILD_8_1_UPLOAD_WORKFLOW = '.github/workflows/testflight-8-1-upload.yml'
BUILD_9_1_UPLOAD_WORKFLOW = '.github/workflows/testflight-9-1-upload.yml'
BUILD_10_1_UPLOAD_WORKFLOW = '.github/workflows/testflight-10-1-upload.yml'
BUILD_13_1_UPLOAD_WORKFLOW = '.github/workflows/testflight-13-1-upload.yml'
BUILD_14_1_UPLOAD_WORKFLOW = '.github/workflows/testflight-14-1-upload.yml'
BUILD_15_1_UPLOAD_WORKFLOW = '.github/workflows/testflight-15-1-upload.yml'
BUILD_16_1_UPLOAD_WORKFLOW = '.github/workflows/testflight-16-1-upload.yml'
BUILD_17_1_UPLOAD_WORKFLOW = '.github/workflows/testflight-17-1-upload.yml'
BUILD_18_1_UPLOAD_WORKFLOW = '.github/workflows/testflight-18-1-upload.yml'
BUILD_19_1_UPLOAD_WORKFLOW = '.github/workflows/testflight-19-1-upload.yml'
BUILD_20_1_UPLOAD_WORKFLOW = '.github/workflows/testflight-20-1-upload.yml'
BUILD_21_1_UPLOAD_WORKFLOW = '.github/workflows/testflight-21-1-upload.yml'
BUILD_22_1_UPLOAD_WORKFLOW = '.github/workflows/testflight-22-1-upload.yml'
BUILD_23_1_UPLOAD_WORKFLOW = '.github/workflows/testflight-23-1-upload.yml'
BUILD_24_1_UPLOAD_WORKFLOW = '.github/workflows/testflight-24-1-upload.yml'
BUILD_25_1_UPLOAD_WORKFLOW = '.github/workflows/testflight-25-1-upload.yml'
BUILD_26_1_UPLOAD_WORKFLOW = '.github/workflows/testflight-26-1-upload.yml'
BUILD_27_1_UPLOAD_WORKFLOW = '.github/workflows/testflight-27-1-upload.yml'
BUILD_28_1_UPLOAD_WORKFLOW = '.github/workflows/testflight-28-1-upload.yml'
BUILD_30_1_UPLOAD_WORKFLOW = '.github/workflows/testflight-30-1-upload.yml'
BUILD_31_1_UPLOAD_WORKFLOW = '.github/workflows/testflight-31-1-upload.yml'
BUILD_33_1_UPLOAD_WORKFLOW = '.github/workflows/testflight-33-1-upload.yml'
BUILD_34_1_UPLOAD_WORKFLOW = '.github/workflows/testflight-34-1-upload.yml'
BUILD_35_1_UPLOAD_WORKFLOW = '.github/workflows/testflight-35-1-upload.yml'
BUILD_39_1_UPLOAD_WORKFLOW = '.github/workflows/testflight-39-1-upload.yml'
BUILD_40_1_UPLOAD_WORKFLOW = '.github/workflows/testflight-40-1-upload.yml'
BUILD_41_1_UPLOAD_WORKFLOW = '.github/workflows/testflight-41-1-upload.yml'
BUILD_42_1_UPLOAD_WORKFLOW = '.github/workflows/testflight-42-1-upload.yml'
BUILD_43_1_UPLOAD_WORKFLOW = '.github/workflows/testflight-43-1-upload.yml'
BUILD_44_1_UPLOAD_WORKFLOW = '.github/workflows/testflight-44-1-upload.yml'
BUILD_45_1_UPLOAD_WORKFLOW = '.github/workflows/testflight-45-1-upload.yml'
BUILD_46_2_UPLOAD_WORKFLOW = '.github/workflows/testflight-46-2-upload.yml'
BUILD_47_2_UPLOAD_WORKFLOW = '.github/workflows/testflight-47-2-upload.yml'
BUILD_48_1_UPLOAD_WORKFLOW = '.github/workflows/testflight-48-1-upload.yml'
BUILD_49_1_UPLOAD_WORKFLOW = '.github/workflows/testflight-49-1-upload.yml'
BUILD_50_2_UPLOAD_WORKFLOW = '.github/workflows/testflight-50-2-upload.yml'
BUILD_51_1_UPLOAD_WORKFLOW = '.github/workflows/testflight-51-1-upload.yml'
BUILD_52_1_UPLOAD_WORKFLOW = '.github/workflows/testflight-52-1-upload.yml'
BUILD_53_2_UPLOAD_WORKFLOW = '.github/workflows/testflight-53-2-upload.yml'
BUILD_54_1_UPLOAD_WORKFLOW = '.github/workflows/testflight-54-1-upload.yml'
BUILD_56_1_UPLOAD_WORKFLOW = '.github/workflows/testflight-56-1-upload.yml'
BUILD_57_1_UPLOAD_WORKFLOW = '.github/workflows/testflight-57-1-upload.yml'
BUILD_59_1_UPLOAD_WORKFLOW = '.github/workflows/testflight-59-1-upload.yml'
# Each pinned upload workflow: its own confirmation phrase and the exact signed archive it may send.
PINNED_UPLOADS = {
    UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_2_1_TO_TESTFLIGHT', (
        '41306534817', '13083083397', '496ca56541f3a104f8d39b1040c0d8d30fe186c7',
        '35b18b8db58b967a39e03badc0cfafe8e747ebdbe4d9a398bfd060350ddf0680',
        "source_id = 41306534817", "artifact_id = 13083083397", 'waqar-2.1-ipa',
        "run.get('run_number') == 2", "str(app['CFBundleVersion']) == '2.1'")),
    QIBLA_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_3_1_TO_TESTFLIGHT', (
        '41338985814', '13096388108', 'cc674a4eaa2663cd71db2204c0044c7a5ed59d26',
        '646c8ae48f617ed70c0fceb7eb0d628e30b29abb851edbe2b46a122ce3a81778',
        "source_id = 41338985814", "artifact_id = 13096388108", 'waqar-3.1-ipa',
        "run.get('run_number') == 3", "str(app['CFBundleVersion']) == '3.1'")),
    HOME_UFUQ_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_4_1_TO_TESTFLIGHT', (
        '41489118572', '13162289817', '8dff518de08d47dbeee2d1e93c928f719c82a25d',
        'b9f118c6abb582cd7df987a356373018352ca1cccfd9c68006fd8632c9c5e7d2',
        "source_id = 41489118572", "artifact_id = 13162289817", 'waqar-4.1-ipa',
        "run.get('run_number') == 4", "str(app['CFBundleVersion']) == '4.1'")),
    BUILD_5_1_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_5_1_TO_TESTFLIGHT', (
        '41531489202', '13181268968', '71ac0b7d39b7c045fe0727188fcade8a79aa0b57',
        '9176fe156eaa5df10831bd18e68e29af3ba31f173ff41be7be8a616b86ece41a',
        "source_id = 41531489202", "artifact_id = 13181268968", 'waqar-5.1-ipa',
        "run.get('run_number') == 5", "str(app['CFBundleVersion']) == '5.1'")),
    BUILD_6_1_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_6_1_TO_TESTFLIGHT', (
        '41625960259', '13226241223', '52354210513b7bea033144fce3ea8b785266ec08',
        '58a8b13c5822b863dba020876c1d475672710d7201551b6f905a0f37640ae4ab',
        "source_id = 41625960259", "artifact_id = 13226241223", 'waqar-6.1-ipa',
        "run.get('run_number') == 6", "str(app['CFBundleVersion']) == '6.1'")),
    BUILD_7_1_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_7_1_TO_TESTFLIGHT', (
        '41706095140', '13264774432', '024a018af7bb1ff4711d786c2ae59a7f6e6e6c5e',
        '8088b4725c7800b706a5e0c754390e373b2a4c4a8c0fa89ce2a4f5f1bb53fff9',
        "source_id = 41706095140", "artifact_id = 13264774432", 'waqar-7.1-ipa',
        "run.get('run_number') == 7", "str(app['CFBundleVersion']) == '7.1'")),
    BUILD_8_1_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_8_1_TO_TESTFLIGHT', (
        '41748472767', '13284352656', '81eabf90022f9df7a7914a38cd541ed2dee961be',
        '3122beb708065b0f101545e3e76fe25cbcdcb930535412ca818d180160790251',
        "source_id = 41748472767", "artifact_id = 13284352656", 'waqar-8.1-ipa',
        "run.get('run_number') == 8", "str(app['CFBundleVersion']) == '8.1'")),
    BUILD_9_1_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_9_1_TO_TESTFLIGHT', (
        '41764901907', '13292002860', '4b1008d7d85aa7469ee9c6ed9293036b6d2f0265',
        'cd492df9b2dfdaf2746a890c06a0c45edb3928fce31aa7da534c620c827bad68',
        "source_id = 41764901907", "artifact_id = 13292002860", 'waqar-9.1-ipa',
        "run.get('run_number') == 9", "str(app['CFBundleVersion']) == '9.1'")),
    BUILD_10_1_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_10_1_TO_TESTFLIGHT', (
        '41841925958', '13329132569', '299ff05f851b1b93863ebf97f9388957c87f0473',
        'bb9e20ad74642b06261c480f6c82e400263c6d75af06b567f40a650cac12c5f0',
        "source_id = 41841925958", "artifact_id = 13329132569", 'waqar-10.1-ipa',
        "run.get('run_number') == 10", "str(app['CFBundleVersion']) == '10.1'")),
    BUILD_13_1_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_13_1_TO_TESTFLIGHT', (
        '44140662224', '14354676672', 'a6d97dc29c6c96036128cf760cd95d6cf50bca0a',
        '41d25f7923e35971d215dfbaa474f3b4f75e4d46905ff08e08a7e2e8c9516f5c',
        "source_id = 44140662224", "artifact_id = 14354676672", 'waqar-13.1-ipa',
        "run.get('run_number') == 13", "str(app['CFBundleVersion']) == '13.1'")),
    BUILD_14_1_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_14_1_TO_TESTFLIGHT', (
        '44560483984', '14550271419', '4dd73a2068e4020a27f4522eea9347337e5b41c8',
        '6346b38285b677cb702a582ff4bb817f2709e87eb094db5394b6a0261547cb8a',
        "source_id = 44560483984", "artifact_id = 14550271419", 'waqar-14.1-ipa',
        "run.get('run_number') == 14", "str(app['CFBundleVersion']) == '14.1'")),
    BUILD_15_1_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_15_1_TO_TESTFLIGHT', (
        '44617184889', '14576390991', '504922c8467df897e0163b9675012861823b8e23',
        '649a0e82fd7ab7d9f6cc545945863da0e4bd916736e7b0eff4140d93d31f7502',
        "source_id = 44617184889", "artifact_id = 14576390991", 'waqar-15.1-ipa',
        "run.get('run_number') == 15", "str(app['CFBundleVersion']) == '15.1'")),
    BUILD_16_1_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_16_1_TO_TESTFLIGHT', (
        '44633355183', '14583380293', '6c00abbfbf32d5ebdb8bcdf630bcde9b7f30a1e3',
        '418e8a1ce604e4cb238eaba12672f90e4d3be8d66aaed23c8e929801c35022c8',
        "source_id = 44633355183", "artifact_id = 14583380293", 'waqar-16.1-ipa',
        "run.get('run_number') == 16", "str(app['CFBundleVersion']) == '16.1'")),
    BUILD_17_1_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_17_1_TO_TESTFLIGHT', (
        '45511301491', '14974714849', '6b9fe5b82b04ecbccfa9ac0a40ca50df6c133d0e',
        '5995b8a66e5ccd0cec151ff7519f42e424368854a0bf88def6d36650128cdb75',
        "source_id = 45511301491", "artifact_id = 14974714849", 'waqar-17.1-ipa',
        "run.get('run_number') == 17", "str(app['CFBundleVersion']) == '17.1'")),
    BUILD_18_1_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_18_1_TO_TESTFLIGHT', (
        '45682441749', '15054928644', 'deda27c880f024a002bfce4bef6639728dd99f7d',
        '9cd3cbe06cc02bc466f18b4236a3da7b0e422c50b9b33add8890a6aefd6cc04f',
        "source_id = 45682441749", "artifact_id = 15054928644", 'waqar-18.1-ipa',
        "run.get('run_number') == 18", "str(app['CFBundleVersion']) == '18.1'")),
    BUILD_19_1_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_19_1_TO_TESTFLIGHT', (
        '45695869243', '15061681232', 'f7aab6bd12052550e21b865d9da68eac6024cf43',
        '034a205a6d7482e82b17bad06a5207456c54a0ee28902c95fb7cdae9cf1e68c1',
        "source_id = 45695869243", "artifact_id = 15061681232", 'waqar-19.1-ipa',
        "run.get('run_number') == 19", "str(app['CFBundleVersion']) == '19.1'")),
    BUILD_20_1_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_20_1_TO_TESTFLIGHT', (
        '45722841584', '15073780505', 'b6a3726f0fe277e8f538e41a246b94eb613ab1c6',
        'bb5822379664adf31feeb86523fd3f12329d8f6f582cbe608f0ecc82f7cd5aa4',
        "source_id = 45722841584", "artifact_id = 15073780505", 'waqar-20.1-ipa',
        "run.get('run_number') == 20", "str(app['CFBundleVersion']) == '20.1'")),
    BUILD_21_1_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_21_1_TO_TESTFLIGHT', (
        '45903623460', '15157525914', 'c3f5246a28c79ae1ae9da888fd34ee013faa9deb',
        '2dec33ff255b7e117713c065e9868e21efff4102e37fb2a9ba5a279d9c8234bc',
        "source_id = 45903623460", "artifact_id = 15157525914", 'waqar-21.1-ipa',
        "run.get('run_number') == 21", "str(app['CFBundleVersion']) == '21.1'")),
    BUILD_22_1_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_22_1_TO_TESTFLIGHT', (
        '45912073474', '15160931972', 'de36c0d44be019401f98e79e5ffd45a7b29b0f2e',
        'ff8aae0c6601d4fac3e6550acab8f6f73bacbeba7c17968abc26cd6163674327',
        "source_id = 45912073474", "artifact_id = 15160931972", 'waqar-22.1-ipa',
        "run.get('run_number') == 22", "str(app['CFBundleVersion']) == '22.1'")),
    BUILD_23_1_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_23_1_TO_TESTFLIGHT', (
        '45927579996', '15167371512', 'c6486503d8c738d71681a779f925f07b1bfa7fc0',
        '2ecf723e2a22eb53d8df8fe2641b783da57eeb71873843d4bddd25edca66457e',
        "source_id = 45927579996", "artifact_id = 15167371512", 'waqar-23.1-ipa',
        "run.get('run_number') == 23", "str(app['CFBundleVersion']) == '23.1'")),
    BUILD_24_1_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_24_1_TO_TESTFLIGHT', (
        '46000755472', '15198022877', '1affbd1427a62822af175196a5bd1f30576de43f',
        'bea499b6a8e5cceadebb9d11a6a5eeb20deea6c9bce799f7914120a30579dfa6',
        "source_id = 46000755472", "artifact_id = 15198022877", 'waqar-24.1-ipa',
        "run.get('run_number') == 24", "str(app['CFBundleVersion']) == '24.1'")),
    BUILD_25_1_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_25_1_TO_TESTFLIGHT', (
        '46017654341', '15207420960', '6a8c48df67dd3b9fe86cd9f45529fc58b340785a',
        'b3c17f9b8aaa5c6c319f95594ff5da6dfe1529edfb5a33a89d16be5c91f7073f',
        "source_id = 46017654341", "artifact_id = 15207420960", 'waqar-25.1-ipa',
        "run.get('run_number') == 25", "str(app['CFBundleVersion']) == '25.1'")),
    BUILD_26_1_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_26_1_TO_TESTFLIGHT', (
        '46032964988', '15214559529', '6c849774c01b8d8451c4bb742d07bc0cd63db34e',
        '3b234aed2c157b06af570040022e93fc472d86872906c6bf46c91bbf9efda07f',
        "source_id = 46032964988", "artifact_id = 15214559529", 'waqar-26.1-ipa',
        "run.get('run_number') == 26", "str(app['CFBundleVersion']) == '26.1'")),
    BUILD_27_1_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_27_1_TO_TESTFLIGHT', (
        '46375904332', '15356288208', 'b5b42e345a6c7f89e687fde9836dad407b923856',
        'a44cedce0477f417c2656122011905798ca46f9125c6288a09744c3c2cadd447',
        "source_id = 46375904332", "artifact_id = 15356288208", 'waqar-27.1-ipa',
        "run.get('run_number') == 27", "str(app['CFBundleVersion']) == '27.1'")),
    BUILD_28_1_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_28_1_TO_TESTFLIGHT', (
        '46569733785', '15450426129', '23050eb1436b58945bda0dbf119d8d62cd085685',
        '8f7852e6138976269c02b8a3cbc09821f7cbd4b72d0defa130fbe52456e9aa28',
        "source_id = 46569733785", "artifact_id = 15450426129", 'waqar-28.1-ipa',
        "run.get('run_number') == 28", "str(app['CFBundleVersion']) == '28.1'")),
    BUILD_30_1_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_30_1_TO_TESTFLIGHT', (
        '46578377116', '15452779349', '3c83dcc9de716d5b62aea7068e28b0bae9da44b6',
        '60b0e5f7d877c67a75bdb5c6ab89073d28528e2866b6220c07b5d8879489ac02',
        "source_id = 46578377116", "artifact_id = 15452779349", 'waqar-30.1-ipa',
        "run.get('run_number') == 30", "str(app['CFBundleVersion']) == '30.1'")),
    BUILD_31_1_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_31_1_TO_TESTFLIGHT', (
        '46626590305', '15474694884', '1d23d726dc7dff8940321b6f5210ae10b1dc227a',
        '89a771984b957e644df0f97b8435c30a2fbe7144dc9bbaea62be08b8ab25bc3b',
        "source_id = 46626590305", "artifact_id = 15474694884", 'waqar-31.1-ipa',
        "run.get('run_number') == 31", "str(app['CFBundleVersion']) == '31.1'")),
    BUILD_33_1_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_33_1_TO_TESTFLIGHT', (
        '46914561550', '15625260011', 'c858953cc8671da2fc94bc121fd8720900e938bb',
        '6abfe6582baecb19306d7697e876addb1c4f3381b4ccedc039ecd2934a258823',
        "source_id = 46914561550", "artifact_id = 15625260011", 'waqar-33.1-ipa',
        "run.get('run_number') == 33", "str(app['CFBundleVersion']) == '33.1'")),
    BUILD_34_1_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_34_1_TO_TESTFLIGHT', (
        '46988856629', '15662563343', '9b43ca47f532c7a34c085c9a8f93fe5926a70fb6',
        'eee1895312c12f55bd71e34b61f9a05465ce95e65759361595d2eec9d6dd3f57',
        "source_id = 46988856629", "artifact_id = 15662563343", 'waqar-34.1-ipa',
        "run.get('run_number') == 34", "str(app['CFBundleVersion']) == '34.1'")),
    BUILD_35_1_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_35_1_TO_TESTFLIGHT', (
        '47022489669', '15680251999', '97992e5cd270b270f95f8f3e24ba87d57751ec55',
        'c131a6708151c24fdeca9d1294b9ea04c4af8e8ebeeed5a1c80dd45e56a3314e',
        "source_id = 47022489669", "artifact_id = 15680251999", 'waqar-35.1-ipa',
        "run.get('run_number') == 35", "str(app['CFBundleVersion']) == '35.1'")),
    BUILD_39_1_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_39_1_TO_TESTFLIGHT', (
        '47235437777', '15788928217', '367646fc093ada64533944911411e38c1faf2824',
        'b5ebc95bab62b8857896eafc0983a7fde6a8bcec5c93b7d4fdf85e2e2b6525a9',
        "source_id = 47235437777", "artifact_id = 15788928217", 'waqar-39.1-ipa',
        "run.get('run_number') == 39", "str(app['CFBundleVersion']) == '39.1'")),
    BUILD_40_1_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_40_1_TO_TESTFLIGHT', (
        '47255132786', '15802879549', '65db3f311a3d101ac4fb1e5d6979dd3dd9fca741',
        'a047cde394bd1d3bf2b13504a14198c5b81f52fa7a5edd2f8aefc0d762788859',
        "source_id = 47255132786", "artifact_id = 15802879549", 'waqar-40.1-ipa',
        "run.get('run_number') == 40", "str(app['CFBundleVersion']) == '40.1'")),
    BUILD_41_1_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_41_1_TO_TESTFLIGHT', (
        '47792773829', '16046972803', '5eaaf50556097a385d50c037c50cd712f5c1a08d',
        'd1583346e07ad29cc22d23b893d835f8e1b0ec103bc4e1524c665e63dcc8ca3c',
        "source_id = 47792773829", "artifact_id = 16046972803", 'waqar-41.1-ipa',
        "run.get('run_number') == 41", "str(app['CFBundleVersion']) == '41.1'")),
    BUILD_42_1_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_42_1_TO_TESTFLIGHT', (
        '47808240605', '16053943316', 'f9b40ac7cd8e03ca371787d9d954bfdf04cc5566',
        '456f13dcda4ec5b08d178db3aac4f230ff6556beb3fd5cce6c772b874cb9ca7b',
        "source_id = 47808240605", "artifact_id = 16053943316", 'waqar-42.1-ipa',
        "run.get('run_number') == 42", "str(app['CFBundleVersion']) == '42.1'")),
    BUILD_43_1_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_43_1_TO_TESTFLIGHT', (
        '47960337455', '16123039538', '898e9a85a7019266da0b178d077b184888a926b9',
        'aaae0cfd700f0fcf9c0fc05b3ddbdb7b7e8885fc2d553af4cd10fb1051d50607',
        "source_id = 47960337455", "artifact_id = 16123039538", 'waqar-43.1-ipa',
        "run.get('run_number') == 43", "str(app['CFBundleVersion']) == '43.1'")),
    BUILD_44_1_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_44_1_TO_TESTFLIGHT', (
        '48049810837', '16161264222', 'fbb432ff0b939a559d54fca80832edb50119ee38',
        'ba07eebee054c55753efc85e5899c08ce1118a28331aa827e83897558227f560',
        "source_id = 48049810837", "artifact_id = 16161264222", 'waqar-44.1-ipa',
        "run.get('run_number') == 44", "str(app['CFBundleVersion']) == '44.1'")),
    BUILD_45_1_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_45_1_TO_TESTFLIGHT', (
        '49177987348', '16703038316', 'c94f8692db7631149486033e06ed0a8ca6754796',
        'b4ba1f9706c4b6fd6111684fc8e951ff15eeac1b07b9bf7dcd5c83332cabca26',
        "source_id = 49177987348", "artifact_id = 16703038316", 'waqar-45.1-ipa',
        "run.get('run_number') == 45", "str(app['CFBundleVersion']) == '45.1'")),
    BUILD_46_2_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_46_2_TO_TESTFLIGHT', (
        '49327209793', '16779336404', '81f1a9da34a98b614ecf446b25560a1cc7fcfcfc',
        '3e6c760632f287415145b5a50dc411d9ade88d082b67a8a81d9e8fcff96f7c34',
        "source_id = 49327209793", "artifact_id = 16779336404", 'waqar-46.2-ipa',
        "run.get('run_number') == 46", "str(app['CFBundleVersion']) == '46.2'")),
    BUILD_47_2_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_47_2_TO_TESTFLIGHT', (
        '49621898961', '16918839444', '226ac5124a51352d585e36bd8a67115d99c67f61',
        '86e1993857362ce7ec2cd63edcfb7d22f1e5de69a7df325d04fd85133e1bade4',
        "source_id = 49621898961", "artifact_id = 16918839444", 'waqar-47.2-ipa',
        "run.get('run_number') == 47", "str(app['CFBundleVersion']) == '47.2'")),
    BUILD_48_1_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_48_1_TO_TESTFLIGHT', (
        '51204974660', '17608088851', '154901a5eb7b8db94c7331622af553cf4d12f582',
        '5c7ac78ee1cee43b3b6b7b78af3b80e354634702ade08b3ecdc61b31a77e57ad',
        "source_id = 51204974660", "artifact_id = 17608088851", 'waqar-48.1-ipa',
        "run.get('run_number') == 48", "str(app['CFBundleVersion']) == '48.1'")),
    BUILD_49_1_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_49_1_TO_TESTFLIGHT', (
        '51375700176', '17682415918', 'be435f99104072f12e5596043f78aa5f75393b6b',
        '88d3442be9c0bc68eda86258672821ea77fba0259bc4482858e3049bb1c0f8cf',
        "source_id = 51375700176", "artifact_id = 17682415918", 'waqar-49.1-ipa',
        "run.get('run_number') == 49", "str(app['CFBundleVersion']) == '49.1'")),
    BUILD_50_2_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_50_2_TO_TESTFLIGHT', (
        '51863875558', '17880396382', '948b54e630e9d3c5f16d4c43929cc22f51696230',
        '32364fa727af7e66ed186a3be1dc264a50cbd891e392e415bf4f4db037b940d3',
        "source_id = 51863875558", "artifact_id = 17880396382", 'waqar-50.2-ipa',
        "run.get('run_number') == 50", "str(app['CFBundleVersion']) == '50.2'")),
    BUILD_51_1_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_51_1_TO_TESTFLIGHT', (
        '52533338071', '18149972301', 'b8206a07933fff5b09dbce17b89a7fd5af6fcfe0',
        'b6bde65f8c0a88b55b59fa11aad4da5fee97709e0c4c5357b5bef471c1255f78',
        "source_id = 52533338071", "artifact_id = 18149972301", 'waqar-51.1-ipa',
        "run.get('run_number') == 51", "str(app['CFBundleVersion']) == '51.1'")),
    BUILD_52_1_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_52_1_TO_TESTFLIGHT', (
        '52569380754', '18163913713', '0f434079fce8aa73d62e3891c31fce5272482113',
        '0615b460f2999a7561f996af2f0c32bbf132805d8d010b4ef1e9b6c013fd628d',
        "source_id = 52569380754", "artifact_id = 18163913713", 'waqar-52.1-ipa',
        "run.get('run_number') == 52", "str(app['CFBundleVersion']) == '52.1'")),
    BUILD_53_2_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_53_2_TO_TESTFLIGHT', (
        '52656548264', '18203520932', 'f063c2f7be679bb84fca7b90accd9e52d79763ec',
        '05c63ac7d3e0f3b46535975d463605cee911773a0bb8c747e7dcdb27c1b89ab9',
        "source_id = 52656548264", "artifact_id = 18203520932", 'waqar-53.2-ipa',
        "run.get('run_number') == 53", "str(app['CFBundleVersion']) == '53.2'")),
    BUILD_54_1_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_54_1_TO_TESTFLIGHT', (
        '53018810545', '18352283160', '4d8184912c7ca38a2aede606b0fcaaa2af75170b',
        '736ae745527e85f5110b4ea723f4aad18608252c93d0f01420c8083474800b48',
        "source_id = 53018810545", "artifact_id = 18352283160", 'waqar-54.1-ipa',
        "run.get('run_number') == 54", "str(app['CFBundleVersion']) == '54.1'")),
    BUILD_56_1_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_56_1_TO_TESTFLIGHT', (
        '53184807231', '18418364909', '196e2f6be097662681165e9559c0209ddcea1eb7',
        'e43920f0eb9f83bc9066b7172cdcef31703bf36123e10110b570fee42dba1d57',
        "source_id = 53184807231", "artifact_id = 18418364909", 'waqar-56.1-ipa',
        "run.get('run_number') == 56", "str(app['CFBundleVersion']) == '56.1'")),
    BUILD_57_1_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_57_1_TO_TESTFLIGHT', (
        '53198220948', '18426520203', '21cf69e87c60bc880f1c262236666e269435a744',
        '4c5c285dacea2eda5efdcf0ba1737eca88bfe3d94387430fe74099f15ff0f614',
        "source_id = 53198220948", "artifact_id = 18426520203", 'waqar-57.1-ipa',
        "run.get('run_number') == 57", "str(app['CFBundleVersion']) == '57.1'")),
    BUILD_59_1_UPLOAD_WORKFLOW: ('UPLOAD_WAQAR_59_1_TO_TESTFLIGHT', (
        '53208358547', '18429251848', 'e16ef9b3e67e71e3be66a0ec0c9d84ee8204ec64',
        '248bb2180d5c8831989e35ab4cccfcd3aa776590c983ef54a29cdb33e5337601',
        "source_id = 53208358547", "artifact_id = 18429251848", 'waqar-59.1-ipa',
        "run.get('run_number') == 59", "str(app['CFBundleVersion']) == '59.1'")),
}
SIGNING_SECRETS = {'APPLE_DISTRIBUTION_P12_BASE64', 'APPLE_DISTRIBUTION_P12_PASSWORD',
                   'APP_PROVISIONING_PROFILE_BASE64', 'WIDGET_PROVISIONING_PROFILE_BASE64'}

failures: list[str] = []
passes = 0


def check(ok: bool, message: str) -> None:
    global passes
    if ok:
        passes += 1
        print('PASS', message)
    else:
        failures.append(message)
        print('FAIL', message)


def note(message: str) -> None:
    print('NOTE', message)


def git(*args: str) -> str:
    return subprocess.run(['git', *args], cwd=ROOT, capture_output=True, check=True).stdout.decode('utf-8', 'replace')


def plist(path: Path) -> dict:
    return plistlib.loads(path.read_bytes())


def check_identifiers() -> None:
    spec = (STARTER / 'project.yml').read_text(encoding='utf-8')
    bundle_ids = re.findall(r'PRODUCT_BUNDLE_IDENTIFIER:\s*(\S+)', spec)
    check(APP_ID in bundle_ids and WIDGET_ID in bundle_ids, f'project.yml bundle IDs include {APP_ID} and {WIDGET_ID}')
    check(WIDGET_ID.startswith(APP_ID + '.'), 'widget bundle ID is prefixed by the app bundle ID')
    app_ent = plist(STARTER / 'App/Waqar.entitlements')
    check(app_ent == {'com.apple.security.application-groups': [APP_GROUP], 'aps-environment': 'production',
                      'com.apple.developer.associated-domains': ['applinks:waqarapp.com']},
          f'App/Waqar.entitlements: the App Group {APP_GROUP}, production Push Notifications (D184) and the '
          'waqarapp.com dhikr links (D230), nothing else')
    widget_ent = plist(STARTER / 'Widgets/WaqarWidgets.entitlements')
    check(widget_ent == {'com.apple.security.application-groups': [APP_GROUP]},
          f'Widgets/WaqarWidgets.entitlements: only the App Group {APP_GROUP} (no Push Notifications)')
    models = (PRESENTATION / 'WaqarPresentationCore/WaqarPresentationModels.swift').read_text(encoding='utf-8')
    check(f'appGroup = "{APP_GROUP}"' in models, f'WaqarWidgetStorage.appGroup is {APP_GROUP}')
    for rel in ('App/Info.plist', 'Widgets/Info.plist'):
        check(plist(STARTER / rel).get('CFBundleIdentifier') == '$(PRODUCT_BUNDLE_IDENTIFIER)',
              f'{rel}: CFBundleIdentifier comes from the build setting')


def swift_files(roots: list[Path]) -> list[Path]:
    return [p for r in roots if r.is_dir() for p in r.rglob('*.swift') if '/Tests/' not in p.as_posix()]


def used_categories(roots: list[Path]) -> dict[str, list[str]]:
    used: dict[str, list[str]] = {}
    for path in swift_files(roots):
        text = path.read_text(encoding='utf-8', errors='replace')
        for category, pattern in API_PATTERNS.items():
            if re.search(pattern, text):
                used.setdefault(category, []).append(path.relative_to(ROOT).as_posix())
    return used


def check_privacy_manifests() -> None:
    for rel, roots in (('App/PrivacyInfo.xcprivacy', APP_SOURCES), ('Widgets/PrivacyInfo.xcprivacy', WIDGET_SOURCES)):
        path = STARTER / rel
        if not path.is_file():
            check(False, f'{rel} exists')
            continue
        try:
            manifest = plist(path)
        except Exception as error:  # noqa: BLE001 - report any parse failure
            check(False, f'{rel} parses as a property list ({error})')
            continue
        check(manifest.get('NSPrivacyTracking') is False, f'{rel}: NSPrivacyTracking is false')
        check(manifest.get('NSPrivacyTrackingDomains') == [], f'{rel}: no tracking domains')
        check(manifest.get('NSPrivacyCollectedDataTypes') == [], f'{rel}: no collected data types')
        declared = {e.get('NSPrivacyAccessedAPIType'): set(e.get('NSPrivacyAccessedAPITypeReasons', []))
                    for e in manifest.get('NSPrivacyAccessedAPITypes', [])}
        unknown = {c: sorted(r - ALLOWED_REASONS.get(c, set())) for c, r in declared.items() if r - ALLOWED_REASONS.get(c, set())}
        check(not unknown, f'{rel}: only allowed reason codes' + (f' — not allowed: {unknown}' if unknown else ''))
        missing = {c: sorted(r - declared.get(c, set())) for c, r in REQUIRED_REASONS[rel].items() if r - declared.get(c, set())}
        check(not missing, f'{rel}: required reasons declared' + (f' — missing: {missing}' if missing else ''))
        used = used_categories(roots)
        undeclared = {c: files[:3] for c, files in used.items() if c not in declared}
        check(not undeclared, f'{rel}: every required-reason API category used by its linked WAQAR sources is declared'
              + (f' — undeclared: {undeclared}' if undeclared else ''))
        for category in sorted(set(declared) - set(used)):
            note(f'{rel}: {category} declared but not found in scanned sources (review before release)')
    spec = (STARTER / 'project.yml').read_text(encoding='utf-8')
    for rel in REQUIRED_REASONS:
        folder = rel.split('/')[0]
        listed = re.search(rf'- path: {re.escape(rel)}\n\s+buildPhase: resources', spec)
        excluded = re.search(rf'- path: {folder}\n\s+excludes:\n\s+- PrivacyInfo\.xcprivacy', spec)
        check(bool(listed and excluded), f'project.yml copies {rel} as a resource (once)')


def check_info_plists() -> None:
    info = plist(STARTER / 'App/Info.plist')
    for key in ('NSLocationWhenInUseUsageDescription', 'NSLocationAlwaysAndWhenInUseUsageDescription'):
        check(bool(str(info.get(key, '')).strip()), f'App/Info.plist: {key} present')
    # D63 (owner, 2026-11-19): recitations keep playing in the background, so «audio» is allowed;
    # every other background mode stays forbidden except the one below.
    # D228 (owner, 2026-12-21: «ايه اضف اذن الموقع للعمره»): «location» too, so Umrah keeps counting
    # rounds with the phone locked. Only the Umrah screen starts background updates.
    check(set(info.get('UIBackgroundModes', [])) <= {'audio', 'location'},
          'App/Info.plist: UIBackgroundModes is at most «audio» and «location» (Umrah, D228)')
    check('NSUserTrackingUsageDescription' not in info, 'App/Info.plist: no tracking permission prompt')
    widget = plist(STARTER / 'Widgets/Info.plist')
    check(widget.get('NSExtension', {}).get('NSExtensionPointIdentifier') == 'com.apple.widgetkit-extension',
          'Widgets/Info.plist: WidgetKit extension point')
    check('UIBackgroundModes' not in widget, 'Widgets/Info.plist: no UIBackgroundModes')
    check(info.get('ITSAppUsesNonExemptEncryption') is False,
          'App/Info.plist: ITSAppUsesNonExemptEncryption = NO (owner decision X9, OS-provided TLS only)')
    check(info.get('UISupportedInterfaceOrientations') == ['UIInterfaceOrientationPortrait'],
          'App/Info.plist: portrait only (owner decision D13)')
    check(info.get('UIRequiresFullScreen') is True, 'App/Info.plist: UIRequiresFullScreen (owner decision D13)')


def is_credential(path: str) -> bool:
    name = path.rsplit('/', 1)[-1].lower()
    return name.endswith(CREDENTIAL_SUFFIXES) or name.startswith('authkey_')


def check_credentials() -> None:
    tracked = [p for p in git('ls-files', '-z').split('\0') if p]
    hits = [p for p in tracked if is_credential(p)]
    check(not hits, f'no credential files tracked ({len(tracked)} files)' + (f' — found: {hits}' if hits else ''))
    history = {p for p in git('log', '--all', '--name-only', '--pretty=format:').splitlines() if p}
    hits = sorted(p for p in history if is_credential(p))
    check(not hits, f'no credential files anywhere in Git history ({len(history)} paths)' + (f' — found: {hits}' if hits else ''))
    ignore = (ROOT / '.gitignore').read_text(encoding='utf-8')
    missing = [p for p in ('*.p8', '*.p12', '*.cer', '*.mobileprovision', '*.certSigningRequest', '*.keychain-db')
               if f'\n{p}\n' not in f'\n{ignore}\n']
    check(not missing, '.gitignore covers signing material' + (f' — missing: {missing}' if missing else ''))


def check_signing_workflow(rel: str, text: str) -> None:
    """testflight.yml may sign and export, but only by hand, from main, in the protected environment."""
    trigger = re.search(r'^on:\s*\n((?:[ \t]+.*\n|\s*\n)*)', text + '\n', re.M)
    triggers = re.findall(r'^  (\w+):', trigger.group(1), re.M) if trigger else []
    check(triggers == ['workflow_dispatch'], f'{rel}: manual dispatch only (triggers: {triggers})')
    jobs = re.findall(r'^  (\w[\w-]*):\s*$', text.split('\njobs:', 1)[-1], re.M)
    guards = text.count("if: github.ref == 'refs/heads/main'")
    check(bool(jobs) and guards >= len(jobs), f'{rel}: every job runs from main only ({guards} guards, {len(jobs)} jobs)')
    check(re.search(r'^\s+environment: testflight\s*$', text, re.M) is not None, f'{rel}: signing job uses the testflight environment')
    used = set(re.findall(r'secrets\.(\w+)', text))
    check(bool(used) and used <= SIGNING_SECRETS, f'{rel}: only the signing secrets are used ({sorted(used)})')
    uploads = sorted({m.group(0) for m in UPLOAD_STEPS.finditer(text)})
    check(not uploads, f'{rel}: no upload step (Phase 10 adds it after owner approval)' + (f' — found: {uploads}' if uploads else ''))
    check('security delete-keychain' in text and 'if: always()' in text, f'{rel}: always removes the temporary keychain')
    check(text.count('persist-credentials: false') == text.count('actions/checkout@'), f'{rel}: checkout keeps no credentials')
    check(re.search(r'^permissions:\s*\n\s+contents:\s*read\s*$', text, re.M) is not None,
          f'{rel}: workflow token is read-only by default')


def check_workflows() -> None:
    for path in sorted((ROOT / '.github/workflows').glob('*.y*ml')):
        rel = path.relative_to(ROOT).as_posix()
        lines = [line for line in path.read_text(encoding='utf-8').splitlines() if not line.lstrip().startswith('#')]
        text = '\n'.join(lines)
        if rel == SIGNING_WORKFLOW:
            check_signing_workflow(rel, text)
            continue
        if rel == OWNER_IPHONE_WORKFLOW:
            check(re.search(r'^on:\s*\n\s+workflow_dispatch:\s*\n\s*\npermissions:\s*\n\s+contents:\s*read\s*$', text, re.M) is not None, f'{rel}: manual dispatch only, read-only token')
            check(text.count("if: github.ref == 'refs/heads/main'") == 1 and 'environment: testflight' in text, f'{rel}: main only, protected environment')
            check(set(re.findall(r'secrets\.(\w+)', text)) == {'APPLE_DISTRIBUTION_P12_BASE64', 'APPLE_DISTRIBUTION_P12_PASSWORD', 'OWNER_IPHONE_UDID',
                  'ASC_KEY_ID', 'ASC_ISSUER_ID', 'ASC_PRIVATE_KEY'}, f'{rel}: only the certificate, the API key and the iPhone')
            check('DISTRIBUTION: ad-hoc' in text and not UPLOAD_STEPS.search(text), f'{rel}: Ad Hoc, and never uploads to Apple')
            check('if: always()' in text and 'security delete-keychain' in text and 'rm -rf "$SIGNING_DIR"' in text, f'{rel}: always removes keychain and signing files')
            continue
        if rel == DIAGNOSTIC_WORKFLOW:
            check('workflow_dispatch:' in text and 'pull_request:' not in text and 'push:' not in text,
                  f'{rel}: manual dispatch only')
            check(text.count("if: github.ref == 'refs/heads/main'") == 1,
                  f'{rel}: main-only guard')
            check('environment: testflight' in text and 'runs-on: macos-26' in text,
                  f'{rel}: macOS and protected testflight environment')
            used = set(re.findall(r'secrets\.(\w+)', text))
            check(used == {'APPLE_DISTRIBUTION_P12_BASE64', 'APPLE_DISTRIBUTION_P12_PASSWORD'},
                  f'{rel}: only the two certificate secrets')
            check('trap cleanup EXIT' in text and 'security delete-keychain' in text
                  and 'rm -rf "$tmp"' in text, f'{rel}: automatic cleanup')
            check('openssl pkcs12' in text and 'security import' in text,
                  f'{rel}: only certificate diagnosis')
            forbidden = ('xcodebuild', 'curl ', 'wget ', 'iTMSTransporter', 'altool',
                         'fastlane', 'actions/upload-artifact', 'actions/checkout',
                         'https://', 'http://', 'git push')
            check(not any(term in text for term in forbidden) and not UPLOAD_STEPS.search(text),
                  f'{rel}: no network, checkout, archive or upload')
            check('permissions:\n  contents: read' in text, f'{rel}: read-only token')
            continue
        if rel in PINNED_UPLOADS:
            approved_confirmation, approved_tokens = PINNED_UPLOADS[rel]
            # The build number is <run_number>.<run_attempt>: 46.2 is the second attempt of run 46.
            build = next((m.group(1) for t in approved_tokens
                          for m in [re.search(r"CFBundleVersion'\]\) == '\d+\.(\d+)'", t)] if m), '1')
            other_confirmations = [c for r, (c, _) in PINNED_UPLOADS.items() if r != rel]
            trigger = re.search(r'^on:\s*\n((?:[ \t]+.*\n|\s*\n)*)', text + '\n', re.M)
            triggers = re.findall(r'^  (\w+):', trigger.group(1), re.M) if trigger else []
            check(triggers == ['workflow_dispatch'], f'{rel}: upload never runs automatically')
            jobs = re.findall(r'^  (\w[\w-]*):\s*$', text.split('\njobs:', 1)[-1], re.M)
            check(jobs == ['verify', 'upload'] and text.count("if: github.ref == 'refs/heads/main'") == 2,
                  f'{rel}: exactly two jobs, both main-only')
            check('needs: verify' in text and 'environment: testflight' in text
                  and 'runs-on: macos-26' in text, f'{rel}: gated protected upload job on macOS')
            used = set(re.findall(r'secrets\.(\w+)', text))
            check(used == {'ASC_KEY_ID', 'ASC_ISSUER_ID', 'ASC_PRIVATE_KEY'},
                  f'{rel}: only three App Store Connect API credentials')
            check('inputs.confirm_upload' in text and approved_confirmation in text
                  and not any(other in text for other in other_confirmations),
                  f'{rel}: explicit, build-specific human upload confirmation required')
            check(all(token in text for token in (
                *approved_tokens,
                "digest == os.environ['EXPECTED_IPA_SHA256']",
                "run.get('conclusion') == 'success'",
                f"run.get('run_attempt') == {build}",
                "run.get('head_branch') == 'main'",
                "run.get('event') == 'workflow_dispatch'",
            )), f'{rel}: only the exact approved signed archive, build and SHA-256 can be uploaded')
            check(text.count('xcrun altool --upload-app') == 1 and 'gh run download' in text
                  and 'xcodebuild' not in text and 'security import' not in text,
                  f'{rel}: only one Apple upload; reuses signed IPA, never re-signs')
            check('if: always()' in text and 'rm -rf "$RUNNER_TEMP/waqar-upload"' in text
                  and 'rm -f "$RUNNER_TEMP/waqar-upload-status.log"' in text,
                  f'{rel}: always removes downloaded IPA, key and temporary logs')
            check('actions/upload-artifact' not in text and text.count('persist-credentials: false') ==
                  text.count('actions/checkout@'), f'{rel}: no artifact or repo credentials retained')
            check(re.search(r'^permissions:\s*\n\s+contents:\s*read\s*$', text, re.M) is not None,
                  f'{rel}: workflow token read-only by default')
            continue
        steps = sorted({m.group(0) for m in FORBIDDEN_STEPS.finditer(text)})
        check(not steps, f'{rel}: no archive, export, signing or upload step' + (f' — found: {steps}' if steps else ''))
        check('secrets.' not in text, f'{rel}: references no secrets')
        check(re.search(r'^permissions:\s*\n\s+contents:\s*read\s*$', text, re.M) is not None,
              f'{rel}: workflow token is read-only')


def github_token() -> str | None:
    token = os.environ.get('GITHUB_TOKEN') or os.environ.get('GH_TOKEN')
    if token:
        return token
    try:
        out = subprocess.run(['gh', 'auth', 'token'], capture_output=True, text=True, check=True, timeout=20)
        if out.stdout.strip():
            return out.stdout.strip()
    except (OSError, subprocess.SubprocessError):
        pass
    # The credential Git already uses for github.com (e.g. Git Credential Manager); never echoed.
    try:
        out = subprocess.run(['git', 'credential', 'fill'], input='protocol=https\nhost=github.com\n\n',
                             capture_output=True, text=True, check=True, timeout=30,
                             env={**os.environ, 'GIT_TERMINAL_PROMPT': '0'})
        fields = dict(line.split('=', 1) for line in out.stdout.splitlines() if '=' in line)
        return fields.get('password') or None
    except (OSError, subprocess.SubprocessError):
        return None


def api(token: str, path: str) -> dict | None:
    request = urllib.request.Request(f'https://api.github.com/repos/{REPO}{path}', headers={
        'Authorization': f'Bearer {token}', 'Accept': 'application/vnd.github+json', 'X-GitHub-Api-Version': '2022-11-28'})
    for attempt in range(3):
        try:
            with urllib.request.urlopen(request, timeout=30) as response:
                return json.load(response)
        except urllib.error.HTTPError as error:
            note(f'GitHub API {path}: HTTP {error.code}')
            return None
        except urllib.error.URLError as error:
            if attempt == 2:
                note(f'GitHub API {path}: {error.reason}')
    return None


def check_github() -> None:
    token = github_token()
    if not token:
        check(False, 'GitHub token available (set GITHUB_TOKEN or sign in with gh)')
        return
    responses = {key: api(token, path) for key, path in (
        ('secrets', '/actions/secrets?per_page=100'),
        ('env_secrets', '/environments/testflight/secrets?per_page=100'),
        ('variables', '/actions/variables?per_page=100'),
        ('policies', '/environments/testflight/deployment-branch-policies'))}
    unread = [key for key, value in responses.items() if value is None]
    check(not unread, 'GitHub metadata read' + (f' — could not read: {unread} (nothing below is verified for them)' if unread else ''))
    repo_secrets = {s['name'] for s in (responses['secrets'] or {}).get('secrets', [])}
    env_secrets = {s['name'] for s in (responses['env_secrets'] or {}).get('secrets', [])}
    available = repo_secrets | env_secrets
    if responses['secrets'] is not None:
        for name in ('ASC_KEY_ID', 'ASC_ISSUER_ID'):
            check(name in available, f'secret {name} exists (name only)')
        for name in ('ASC_PRIVATE_KEY', 'APPLE_DISTRIBUTION_P12_BASE64', 'APPLE_DISTRIBUTION_P12_PASSWORD',
                     'APP_PROVISIONING_PROFILE_BASE64', 'WIDGET_PROVISIONING_PROFILE_BASE64'):
            where = 'testflight environment' if name in env_secrets else 'repository' if name in repo_secrets else None
            print('INFO' if where else 'PENDING', f'secret {name}: ' + (f'exists ({where})' if where else 'not added yet'))
    if responses['variables'] is not None:
        variables = {v['name']: v.get('value', '') for v in responses['variables'].get('variables', [])}
        check(variables.get('APPLE_TEAM_ID') == TEAM_ID, f'variable APPLE_TEAM_ID is {TEAM_ID}')
        check(variables.get('APP_BUNDLE_ID') == APP_ID, f'variable APP_BUNDLE_ID is {APP_ID}')
        for name, expected in (('WAQAR_WIDGET_BUNDLE_ID', WIDGET_ID), ('WAQAR_APP_GROUP_ID', APP_GROUP)):
            if name in variables:
                check(variables[name] == expected, f'optional variable {name} is {expected}')
            else:
                note(f'optional variable {name} not set (the project uses {expected})')
        leaked = [n for n in variables if re.search(r'KEY|P12|PASSWORD|PROFILE|PRIVATE', n) and n != 'ASC_KEY_ID']
        check(not leaked, 'no credential-like names stored as plain Variables' + (f' — found: {leaked}' if leaked else ''))
    if responses['policies'] is not None:
        names = [p.get('name') for p in responses['policies'].get('branch_policies', [])]
        check(names == ['main'], 'testflight environment deploys from main only')


def main() -> int:
    check_identifiers()
    check_privacy_manifests()
    check_info_plists()
    check_credentials()
    check_workflows()
    if '--github' in sys.argv[1:]:
        check_github()
    print(f'RESULT: {passes}/{passes + len(failures)} checks passed')
    return 1 if failures else 0


if __name__ == '__main__':
    sys.exit(main())
