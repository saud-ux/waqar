#!/usr/bin/env python3
"""books-meta.json: title and page link of every book in every language, from IslamHouse.com itself; names and direction of the languages."""
import json,os,re,time,html,sys,urllib.request
HERE=os.path.dirname(os.path.abspath(__file__)); P=os.path.join(HERE,'web','pages'); os.makedirs(P,exist_ok=True)
def get(u,p):
    if os.path.exists(p): return open(p,encoding='utf-8').read()
    for t in range(4):
        try: s=urllib.request.urlopen(urllib.request.Request(u,headers={'User-Agent':'Mozilla/5.0'}),timeout=60).read().decode('utf-8','replace'); break
        except Exception as e:
            print('retry',u,e,flush=True); time.sleep(3*2**t); s=''
    if s: open(p,'w',encoding='utf-8').write(s)
    time.sleep(.5); return s
def group(i):
    s=get(f'https://islamhouse.com/search/item_translations_v2.php?id={i}',os.path.join(P,f'group-{i}.json')); g={}
    for t in json.loads(s)['translations']:
        if t['id']>g.get(t['language'],(0,))[0]: g[t['language']]=(t['id'],t['url'])
    return g
HISN=group(2846907); HISN['en']=(2846907,'https://islamhouse.com/en/books/2846907'); OLD={'tl':(1091,'https://islamhouse.com/tl/books/1091')}
AR='https://islamhouse.com/ar/books/%d/'
# our number: (Arabic title, version, pages by language, Arabic page)
B={**{i:('حصن المسلم من أذكار الكتاب والسنة','',{l:(i,f'https://islamhouse.com/{l}/books/{i}')},AR%2842277) for l,i in (('id',2846946),('ru',2846938),('tr',2846936),('de',247027))},
 12306:('حصن المسلم','4.0',HISN,AR%2842277),819:('حصن المسلم من أذكار الكتاب والسنة','2',HISN,AR%2842277),304:('حصن المسلم من أذكار الكتاب والسنة','2',{},AR%2522),
 44:('حصن المسلم من أذكار الكتاب والسنة','1',{**HISN,**OLD},AR%2522),
 861:('حصن المسلم من أذكار الكتاب والسنة','',{'tr':(861,'https://islamhouse.com/tr/books/861')},AR%2522),2829400:('حصن المسلم من أذكار الكتاب والسنة','',{'it':(2829400,'https://islamhouse.com/it/books/2829400')},AR%2522),
 2778524:('حصن المسلم من أذكار الكتاب والسنة','',{'kk':(2778524,'https://islamhouse.com/kk/books/2778524')},AR%2522),2823115:('كتاب الأذكار والأدعية','',{'mg':(2823115,'https://islamhouse.com/mg/books/2823115')},'https://islamhouse.com/mg/books/2823115/'),
 12290:('الأذكار التي تقال صباحًا ومساءً','2',group(2837071),'https://islamhouse.com/ar/articles/2837071/'),1170:('الدعاء ويليه العلاج بالرقى من الكتاب والسنة','3',group(2842390),AR%2842390),
 12299:('الدعاء ويليه العلاج بالرقى من الكتاب والسنة','2',{},AR%2842390),1159:('أدعية جامعة من القرآن والسنة','1',group(2839898),AR%2839898),784:('الأذكار التي تقال صباحًا ومساءً','1',group(2837071),'https://islamhouse.com/ar/articles/2837071/'),
 772:('ما لا يسع أطفال المسلمين جهله','4',group(2829179),AR%2829179),230:('ما لا يسع أطفال المسلمين جهله','1',group(2829179),AR%2829179),19:('الدعاء من الكتاب والسنة','',{},AR%2842390)}
L={r[0]:r[1:] for r in (x.split('|') for x in '''en|English|English
fr|Français|French
es|Español|Spanish
pt|Português|Portuguese
nl|Nederlands|Dutch
hu|Magyar|Hungarian
mk|Македонски|Macedonian
ka|ქართული|Georgian
hi|हिन्दी|Hindi
ur|اردو|Urdu
fa|فارسی|Persian
ps|پښتو|Pashto
gu|ગુજરાતી|Gujarati
te|తెలుగు|Telugu
ta|தமிழ்|Tamil
ml|മലയാളം|Malayalam
si|සිංහල|Sinhala
rw|Ikinyarwanda|Kinyarwanda
lt|Lietuvių|Lithuanian
it|Italiano|Italian
tr|Türkçe|Turkish
kk|Қазақша|Kazakh
ky|Кыргызча|Kyrgyz
ja|日本語|Japanese
th|ไทย|Thai
tl|Tagalog|Tagalog
ug|ئۇيغۇرچە|Uyghur
yo|Yorùbá|Yoruba
mnk|ߡߊ߲߬ߘߌ߲߬ߞߊ|Mandinka (N'Ko)
ms|Bahasa Melayu|Malay
mg|Malagasy|Malagasy
vi|Tiếng Việt|Vietnamese
as|অসমীয়া|Assamese
uk|Українська|Ukrainian
prs|دری|Dari
ha|Hausa|Hausa
bs|Bosanski|Bosnian
ne|नेपाली|Nepali
ru|Русский|Russian
de|Deutsch|German
id|Bahasa Indonesia|Indonesian
bn|বাংলা|Bengali
am|አማርኛ|Amharic
az|Azərbaycanca|Azerbaijani
da|Dansk|Danish
dv|ދިވެހި|Divehi
ff|Fulfulde|Fula
lg|Luganda|Luganda
lo|ລາວ|Lao
rn|Ikirundi|Kirundi
ro|Română|Romanian
sq|Shqip|Albanian
sw|Kiswahili|Swahili
tg|Тоҷикӣ|Tajik
kn|ಕನ್ನಡ|Kannada
cs|Čeština|Czech
fi|Suomi|Finnish
hy|Հայերեն|Armenian
ku|کوردی|Kurdish
mos|Mooré|Mossi
no|Norsk|Norwegian
pl|Polski|Polish
km|ខ្មែរ|Khmer
kmr|Kurmancî|Kurdish (Kurmanji)
zh|中文|Chinese
ak|Akan|Akan
bg|Български|Bulgarian
bm|Bamanankan|Bambara
el|Ελληνικά|Greek
so|Soomaali|Somali
uz|Oʻzbekcha|Uzbek
wo|Wolof|Wolof'''.split('\n'))}
RTL={'ur','fa','ps','ug','prs','dv','ku','mnk'}
need=json.load(open(os.path.join(HERE,'needed-books.json')))          # [[language, book]…] written by build_adhkar.py
out={'books':{str(b):dict(title=t,version=v,url=u,titles={},urls={}) for b,(t,v,g,u) in B.items()},'languages':{l:dict(native=n,english=e,dir='rtl' if l in RTL else 'ltr') for l,(n,e) in L.items()}}
for l,b in need:
    g=B[b][2].get(l)
    if not g: print('no page in the language itself:',l,b); continue
    h=get(g[1],os.path.join(P,f'{l}-{g[0]}.html')); m=re.search(r'<h1[^>]*>(.*?)</h1>',h,re.S)
    if not m: print('no title',l,b,g); continue
    out['books'][str(b)]['titles'][l]=re.sub(r'\s+',' ',html.unescape(re.sub('<[^>]+>','',m.group(1)))).strip(); out['books'][str(b)]['urls'][l]=g[1].rstrip('/')+'/'
json.dump(out,open(os.path.join(HERE,'books-meta.json'),'w',encoding='utf-8'),ensure_ascii=False,indent=1)
