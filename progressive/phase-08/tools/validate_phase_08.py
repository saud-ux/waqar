#!/usr/bin/env python3
"""Offline static/asset and syntax audit; DOES NOT compile UIKit/SwiftUI/WidgetKit."""
from __future__ import annotations
import hashlib, json, plistlib, subprocess, sys, zipfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[3]
STARTER=ROOT/'progressive/phase-08/WaqarXcodeStarter'
OLD=Path('/mnt/data/WAQAR_PROGRESSIVE_BUILD_PHASE_07_2026-10-26.zip')
errors=[]
def check(predicate,message):
    if not predicate: errors.append(message)

def sha(data): return hashlib.sha256(data).hexdigest()

check(STARTER.exists(),'missing Xcode starter')
check((STARTER/'project.yml').exists(),'missing project.yml')
check((STARTER/'App/Assets.xcassets/AppIcon.appiconset/Waqar-AppIcon-1024.png').exists(),'missing approved C Light AppIcon')
check((STARTER/'generate_project.sh').exists(),'missing generation script')
ui=(STARTER/'App/WaqarApp.swift').read_text(encoding='utf-8')
# D23 (2026-11-03): القبلة replaced the الصلاة tab.
for name in ('الرئيسية','القرآن','الأذكار','القبلة','المزيد'):
    check(name in ui,'missing main tab '+name)
check(ui.count('.tabItem')==5,'expected 5 tab items')
widgets=(STARTER/'Widgets/WaqarWidgets.swift').read_text(encoding='utf-8')
# 2026-11-06: keep the original 16 kinds and register a SEPARATE 17th prayer widget.
# D185 (2026-12-04): two NEW Lock Screen adhkar kinds (circle, card) and an iOS 18 control, kept
# in their own file; the seventeen earlier kinds are untouched.
# D238 (2026-12-22): three NEW kinds (prayer list, adhkar counter, listening); one more shared configuration.
# D241 (2026-12-23): two NEW prayer kinds (tidy, countdown) with the shared configuration; D243: «من وقار» (own file).
check(widgets.count('{ waqarWidgetConfiguration(.')==20 and widgets.count('Widget()\n')==27,'expected 20 widget configs plus the two Lock Screen adhkar widgets, the three D238 kinds «من وقار», «اسم اليوم» and «حديث اليوم»')
# D268: «اسم اليوم» stays out of Release builds until the names are reviewed.
check('#if WAQAR_NAMES_WIDGET\n        NameOfDayWidget()\n        #endif' in widgets,'the name of the day must stay behind WAQAR_NAMES_WIDGET')
# The widget list's sample says its verse as the mushaf has it.
check(subprocess.run([sys.executable,str(ROOT/'progressive/phase-08/tools/build_name_sample.py'),'--check']).returncode==0,'NameSample differs from the mushaf')
# D293: the photos of the verse and the hadith cut for the widget, and the widget list's sample hadith as the bundled list has it.
check(subprocess.run([sys.executable,str(ROOT/'progressive/phase-08/tools/build_day_photos.py'),'--check']).returncode==0,'DayPhotos is missing a photo or differs from the hadiths')
lock_adhkar=(STARTER/'Widgets/WaqarLockAdhkarWidgets.swift').read_text(encoding='utf-8')
check('"waqar.widget.lockAdhkar"' in lock_adhkar and '"waqar.widget.lockAdhkarCard"' in lock_adhkar,'Lock Screen adhkar kinds changed')
# D274 (2026-12-29): the system draws a container background in the phone's own light or dark, so every Home Screen ground goes
# through waqarWidgetGround, which gives it the look of the words on it.
for path in sorted((STARTER/'Widgets').glob('*.swift')):
    if path.name!='WaqarLockAdhkarWidgets.swift':
        check('.containerBackground(' not in path.read_text(encoding='utf-8'),f'{path.name}: use waqarWidgetGround, not containerBackground')
check('if #available(iOS 18.0, *) {\n            WaqarAdhkarControl()' in widgets,'the adhkar control must stay behind iOS 18 availability')
check(all(x in widgets for x in ('.systemSmall','.systemMedium','.systemLarge','.accessoryRectangular','.accessoryCircular','.accessoryInline')),'widget family missing')
# Phase 07: widget views live in several files; the countdown must still be the system timer style.
widget_sources=''.join(f.read_text(encoding='utf-8') for f in sorted((STARTER/'Widgets').glob('*.swift')))
check('style: .timer)' in widget_sources,'missing system countdown style')
# The recitations view uses WaqarSurahInfo from WaqarQuranCore directly. The iOS app
# already links that package, but a missing import fails the paid Xcode build.
recitations=(STARTER/'App/Screens/Quran/RecitationsView.swift').read_text(encoding='utf-8')
check('import WaqarQuranCore' in recitations,
      'RecitationsView must import WaqarQuranCore for WaqarSurahInfo')
# Integration PR: the Quran listening dashboard calls these explicit destination parameters.
# Keeping one shared player also makes the mini-player navigate to a live session.
check('init(filter: RecitationFilter = .all, openPlayer: Bool = false)' in recitations,
      'RecitationsView requires filter/openPlayer navigation arguments')
check('private var player: WaqarRecitationPlayer { listening.player }' in recitations
      and 'WaqarAudioStorage.offline' in recitations,
      'RecitationsView must share the app playback and download storage')
home=(STARTER/'App/Screens/HomeScreen.swift').read_text(encoding='utf-8')
check('releasedItems(in: section, verifiedQuranCorpus: library.isAvailable)' in home
      and 'let section: WaqarAdhkarSection =' in home,
      'Home adhkar must use the catalog section type, not the local counter period')

# Cross-file SwiftUI extensions are not caught by swiftc -frontend -parse. Keep this shared
# widget fact in exactly one place; duplicates otherwise fail only on paid Xcode runners.
check(widget_sources.count('var previous: WaqarPrayerWidgetTime?')==1,
      'WaqarWidgetFacts.previous must be declared exactly once across widget sources')
notices=(ROOT/'progressive/phase-07/Sources/WaqarPrayerCore/NotificationPlan.swift').read_text(encoding='utf-8')
check('حان موعد إقامة الصلاة' in notices,'approved iqama copy overwritten')
check('حسب إعداداتك' not in notices,'disallowed iqama copy appears')
check('readiness' not in ui.lower(),'stub text present')
check((ROOT/'progressive/phase-05/data/PROVENANCE_STATUS.json').exists(),'missing official Quran provenance gate')
with open(STARTER/'App/Info.plist','rb') as f: app=plistlib.load(f)
with open(STARTER/'Widgets/Info.plist','rb') as f: w=plistlib.load(f)
check('NSLocationAlwaysAndWhenInUseUsageDescription' in app,'Always location privacy explanation missing')
check('NSLocationWhenInUseUsageDescription' in app,'When In Use privacy explanation missing')
check(w.get('NSExtension',{}).get('NSExtensionPointIdentifier')=='com.apple.widgetkit-extension','invalid widget identifier')
try:
 import yaml
 spec=yaml.safe_load((STARTER/'project.yml').read_text(encoding='utf-8'))
 check(set(spec['targets'])=={'Waqar','WaqarWidgets','WaqarTests','WaqarUITests'},'wrong target list')
 check('Adhan' in spec['packages'],'missing Adhan dependency')
 # Since Phase 02 the Info.plists are hand-maintained files (checked above), referenced by build setting.
 check(spec['targets']['Waqar']['settings']['base'].get('INFOPLIST_FILE')=='App/Info.plist','app target must use App/Info.plist')
 check(spec['targets']['WaqarWidgets']['settings']['base'].get('INFOPLIST_FILE')=='Widgets/Info.plist','widget target must use Widgets/Info.plist')
except Exception as ex:
 errors.append('project YAML invalid or PyYAML missing: '+str(ex))

# Guard exact bytes of old references, original brand and copies, independently of new code.
if OLD.exists():
 with zipfile.ZipFile(OLD) as z:
  protected=[n for n in z.namelist() if n.startswith(('references/','ui-references/','branding/','ready-for-xcode/','notifications/'))]
  for rel in protected:
   check((ROOT/rel).exists(),'old protected asset missing: '+rel)
   if (ROOT/rel).is_file(): check(sha(z.read(rel))==sha((ROOT/rel).read_bytes()),'modified protected asset: '+rel)
  check(len(protected)>=25,'too few protected assets')
  check(sha(z.read('ready-for-xcode/Assets.xcassets/AppIcon.appiconset/Waqar-AppIcon-1024.png')) == sha((STARTER/'App/Assets.xcassets/AppIcon.appiconset/Waqar-AppIcon-1024.png').read_bytes()),'copied AppIcon differs from approved original')
  print('Preserved protected assets:',len(protected))
else:
 print('Warning: previous Phase-07 ZIP missing; cannot hash-compare old assets',file=sys.stderr)

files=list((STARTER/'App').rglob('*.swift'))+list((STARTER/'Widgets').rglob('*.swift'))
for file in files:
 try:
  result=subprocess.run(['swiftc','-frontend','-parse',str(file)],capture_output=True,text=True)
 except FileNotFoundError:
  errors.append('swiftc not found: install a Swift toolchain (macOS/Linux) to run the syntax-parse step')
  break
 check(result.returncode==0,'syntax parse failed: '+str(file)+' '+result.stderr[:400])
print('Syntax-only parsed iOS Swift files:',len(files))
check(len(files)>=10,'too few SwiftUI/WidgetKit sources')
if errors:
 print('PHASE08_STATIC_VALIDATION_FAILED:')
 for issue in errors: print(' -',issue)
 sys.exit(1)
print('PHASE08_STATIC_VALIDATION_PASS (NOT an Xcode/iPhone build)')
