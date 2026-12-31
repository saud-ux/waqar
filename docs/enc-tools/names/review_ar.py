# Runs inside build_names.py: the short list of facts for the owner.
def pl(vs): return '، '.join(f"{SURANAME[v['surah']]} {v['ayah']}" for v in vs)
F = C['namesFrom']; vf = C['versesFrom']; app = [x for x in names if any(v['from'] == 'app' for v in x['verses'])]; dropped = [o for o in ours if not o['kept']]
ar = lambda ns: '، '.join(ns) or 'لا يوجد'
L = ['# أسماء الله الحسنى في وقار: الحقائق', '',
 f"القائمة: 99 اسمًا جمعها الشيخ {LIST['author']} في كتابه «{LIST['title']}»، {LIST['publisher']}، {LIST['edition']}، ص {LIST['pages']}. [صفحة الكتاب]({LIST['url']}).",
 'منها 81 من القرآن و18 من السنة. قارنّا قائمة التطبيق بصفحتي الكتاب، وهما متطابقتان.', '',
 'الشرح والأحاديث كما نشرتها مواقع IslamHouse.', '', '## الأعداد', '', '| البند | العدد |', '|---|---|', f'| الأسماء | {len(names)} |', f"| أسماء لها آية | {len(F['verse'])} |",
 f"| أسماء لها حديث من HadeethEnc.com | {len(F['hadithEnc'])} |", f"| أسماء لها حديث من صفحة الاسم في TerminologyEnc.com | {len(F['hadithOfTheirPage'])} |",
 f"| أسماء بلا آية ولا حديث | {len(C['namesWithNeither'])} |", f"| شرح من TerminologyEnc.com | {C['meaningFrom'].get('TerminologyEnc.com', 0)} |", f"| شرح من IslamEnc.com | {C['meaningFrom'].get('IslamEnc.com', 0)} |",
 f"| أسماء بلا شرح | {len(C['namesWithoutMeaning'])} |", f'| الآيات من صفحاتهم | {sum(v for k, v in vf.items() if k != "app")} |', f"| الآيات من قائمتنا | {vf.get('app', 0)} |", f'| آيات حذفناها من قائمتنا | {len(dropped)} |', '',
 '## ما يحسن أن تعرفه', '', '- قال الشيخ في كتابه إن عنده ترددًا في إدخال «الحفي»، وكذلك «المحسن».',
 f"- أسماء بلا شرح: {ar(C['namesWithoutMeaning'])}. لم نجد لها صفحة عندهم. يظهر معها الآية والتفسير فقط.",
 '- «المتعالي»: شرحه من صفحة «المتعال». الصفحة نفسها تقول إنهما اسم واحد.',
 f"- أسماء شرحها في صفحة واحدة مع اسم آخر: {ar(C['meaningShared'])}. نقلنا النص كاملًا.",
 '- «الرب» و«الحكم» عند الشيخ من السنة، فدليلهما هنا حديث. موقعهم يذكر لهما آيات أيضًا، ولا تظهر في التطبيق.', '',
 '## آيات من قائمتنا', '', 'ليست في صفحة الاسم عندهم، أو ليس للاسم صفحة. لفظ الاسم موجود في الآية في مصحف التطبيق.', '', '| الاسم | الآيات |', '|---|---|']
L += [f"| {x['name']} | {pl([v for v in x['verses'] if v['from'] == 'app'])} |" for x in app]
L += ['', '## أسماء دليلها حديث', '', '| الاسم | الحديث | من أين |', '|---|---|---|']
L += [f"| {x['name']} | {x['hadithAttribution'].splitlines()[0]}{' (' + x['hadithGrade'] + ')' if 'hadithGrade' in x else ''} | [{'HadeethEnc.com' if 'hadithId' in x else 'TerminologyEnc.com'}]({x['hadithUrl']}) |" for x in names if 'hadith' in x]
L += ['', '## أخطاء في أرقام الآيات عندهم', '', 'نص الآية عندهم صحيح ورقمها خطأ أو ناقص. أخذنا الرقم من مصحف التطبيق، ويلزم إخبارهم.', '', '| الاسم | المكتوب عندهم | الصحيح |', '|---|---|---|']
L += [f"| {c['name']} | {c['written']} | {'، '.join(f'{SURANAME[p[0]]} {p[1]}' for p in c['found'])} |" for c in corrected]
L += ['', '## الأسماء كلها', '', '| الرقم | الاسم | الدليل | صفحة الشرح |', '|---|---|---|---|']
L += [f"| {x['id']} | {x['name']} | {pl(x['verses']) or ('حديث' if 'hadith' in x else 'لا يوجد')} | {'[' + x['source'] + '](' + x['url'] + ')' if 'url' in x else 'لا يوجد'} |" for x in names]
open(f'{HERE}/REVIEW_AR.md', 'w', encoding='utf-8').write('\n'.join(L) + '\n')
