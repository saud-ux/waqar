"""Chooses the paragraphs of the PDF books for the app's adhkar -> {language: (book, {app id: entry})}.
id, ru, tr: tagged PDFs of Hisn al-Muslim (pdfbook.py, pdfmatch.py). de: untagged (depdf.py)."""
from pdfmatch import *
import depdf
PDF={'id':2846946,'ru':2846938,'tr':2846936,'de':247027}
EVELINE={'Dan ketika sore hari beliau membaca,','– вечером же он говорил:','– вечером же он говорил','Akşam olunca şöyle der:','Akşam olunca da şöyle der:','Akşamladığında şöyle der:','Akşama erdiğinde şöyle der:'}
# Places read by eye: I = the line before the Arabic of unit n, T = its paragraph k (0 = the first after the Arabic).
SAME={'MOSQUE_ENTRY_H20':'I37 T37.0 T38.0 T39.0','MOSQUE_EXIT_H21':'I40 T40.0 T41.0 T42.0','AFTER_PRAYER_H66':'T86.0 T86.1 T87.0','AFTER_PRAYER_H67':'T88.0 T88.1 T89.0',
 'AFTER_PRAYER_H69_4':'T92.0','AFTER_PRAYER_H73':'T98.0 T99.0','TRAVEL_H207':'T273.0 T274.0 T275.0 T276.0 T276.1 T277.0','RUQYAH_SUNNAH_H146':'I192 T192.0','HAJJ_ARAFAH_H237_1':'T312.0!',
 'RUQYAH_PAIN_H243_1':'T317.0','PAIN_H243_1':'T317.0','SLEEP_H106_1':'T144.0 T145.0','SICK_HAWQALA_H260_1':'first','AFTER_PRAYER_H69_1':'T313.0','AFTER_PRAYER_H69_3':'T314.0'}
EXPL={'id':{'HOME_ENTRY_H18':'ch11 all','MOSQUE_ENTRY_H20':'I27 T27.1 T28.1 T29.1','MOSQUE_EXIT_H21':'I30 T30.1 T31.1 T32.1','AFTER_PRAYER_H66':'T76.1 T76.2 T77.1','AFTER_PRAYER_H67':'T78.1 T78.2 T79.1',
  'AFTER_PRAYER_H69_1':'T132.1 T132.2','AFTER_PRAYER_H69_2':'T133.1 T133.2','AFTER_PRAYER_H69_3':'T134.1','AFTER_PRAYER_H69_4':'T82.1','SLEEP_H106_1':'T132.1 T132.2','SLEEP_H106_2':'T133.1 T133.2','SLEEP_H106_3':'T134.1 T134.2',
  'SLEEP_H109':'first','FOOD_H178':'I205 T205.1 T205.2 T206.1','FOOD_H179':'T206.2 T207.1 T207.2 T208.1','TRAVEL_H207':'T238.1 T239.1 T240.1 T241.1 T241.2 T241.3 T241.4 T241.5 T242.1',
  'HAJJ_SAFA_MARWA_H236_1':'first','HAJJ_ARAFAH_H237_1':'T267.1','RUQYAH_SUNNAH_H146':'I172 T172.1','RUQYAH_PAIN_H243_1':'T270.1','PAIN_H243_1':'T270.1','SICK_HAWQALA_H260_1':'first'},
 'ru':{**SAME,'HAJJ_SAFA_MARWA_H236_1':'-','SLEEP_H106_2':'-','SLEEP_H106_3':'T314.0','AFTER_PRAYER_H69_2':'-'},
 'tr':{**SAME,'SLEEP_H106_2':'T146.0 T147.0','SLEEP_H106_3':'T148.0 T149.0','AFTER_PRAYER_H69_2':'T146.0 T147.0','AFTER_PRAYER_H66':'-','WUDU_BEFORE_H12':'-','RESTROOM_ENTRY_H10':'-',**{k:'-' for k in ('MORNING_H92','EVENING_H92','MORNING_H93','EVENING_H93','HAJJ_ARAFAH_H237_1')}}}
WHY={**{k:'the translation leaves out «له الملك»; the older edition 861 is used' for k in ('MORNING_H92','EVENING_H92','MORNING_H93','EVENING_H93','HAJJ_ARAFAH_H237_1')},'HAJJ_SAFA_MARWA_H236_1':'the paragraph goes on with a part of the hadith','AFTER_PRAYER_H66':'the second half is only letters, no meaning','WUDU_BEFORE_H12':'only the Arabic in letters','RESTROOM_ENTRY_H10':'only the Arabic in letters','SLEEP_H106_2':'the book has «и хвала…» (and)','AFTER_PRAYER_H69_2':'the book has «и хвала…» (and)'}
COUNTWORD={('id',10):'sepuluh',('id',100):'seratus|100',('ru',10):'десять|Десять',('ru',100):'сто |Сто ',('tr',10):'On kere',('tr',100):'Yüz|yüz'}
DE={19:'all',66:'all',178:'all',179:'all',207:'all',89:[0],'AFTER_PRAYER_H69_1':(240,[0]),'AFTER_PRAYER_H69_2':(106,[1]),'AFTER_PRAYER_H69_3':(241,[0]),'SLEEP_H106_1':(106,[0]),'SLEEP_H106_2':(106,[1]),'SLEEP_H106_3':(106,[2]),
 'RUQYAH_PAIN_H243_1':(12,[0]),'PAIN_H243_1':(12,[0]),'RUQYAH_PAIN_H243_2':(243,[2]),'PAIN_H243_2':(243,[2]),'SICK_HAWQALA_H260_1':(260,[1])}
DE_NO={'MOSQUE_ENTRY_H20':'the item lacks «يبدأ برجله اليمنى ويقول»','MOSQUE_EXIT_H21':'the item lacks «يبدأ برجله اليسرى ويقول»','AFTER_PRAYER_H67':'the item lacks «ثلاثا»','AFTER_PRAYER_H69_4':'one item together with the tasbih','MORNING_H85':'the book has širkihi','EVENING_H85':'the book has širkihi',
 'HAJJ_SAFA_MARWA_H236_1':'inside the story of the hadith','HAJJ_ARAFAH_H237_1':'inside the hadith'}
def tidy(t): return re.sub(r'(?<!\.)\.\.(?![.»])','.',re.sub(r'\s+',' ',t)).strip()
def desk(s): return re.sub(r'(.)\1+',r'\1',skel(''.join(depdf.M.get(c,c) for c in s)))
def select(todo,ref12306,chapter,log):
    out={}
    for l in('id','ru','tr'):
        U=units(l); found,_,near=find(l,todo,ref12306,chapter); res={}
        def para(i,ref):
            t=[x for x in U[i]['tr'] if x not in EVELINE]
            if l=='id':
                k=0                                                     # the letters stand before the meaning
                while len(t)>1 and sameness(ref,t[0])[0]>=(.6 if k==0 else .75): t=t[1:]; k+=1
            return t
        for it in todo:
            i=it['id']; ref=' '.join(ref12306.get(i,[it['ar']])); e=EXPL[l].get(i); us=[]
            if e=='-': log.append((PDF[l],l,i,WHY[i])); continue
            if e and e[0] in 'IT':
                P=[]
                for x in e.split():
                    m=re.match(r'([IT])(\d+)(?:\.(\d+))?(!?)$',x); u=U[int(m.group(2))]; us.append(int(m.group(2)))
                    if u['ch']!=chapter[i] and not i.startswith(('AFTER_PRAYER_H69','SLEEP_H106')) : raise SystemExit(f'{l} {i}: chapter {u["ch"]} is not {chapter[i]}')
                    t=u['intro'][-1] if m.group(1)=='I' else u['tr'][int(m.group(3))]
                    if m.group(4): t=t[:t.index('».')+1]              # the PDF runs the next chapters into this paragraph
                    P.append(t)
            else:
                c=found.get(i)
                if e=='ch11 all': us=[n for n,u in enumerate(U) if u['ch']==11]; assert len(us)==1
                elif not c: continue
                else:
                    best=c[0]; w=COUNTWORD.get((l,it['c']))
                    if w and len(c)>1:
                        c2=[x for x in c if x[1]==1 and any(re.search(w,t) for t in U[x[3]]['tr'])]
                        if c2: best=c2[0]
                    us=list(range(best[3],best[3]+best[1]))
                P=[t for n in us for t in para(n,ref)]
                if e=='first': P=P[:1]
            if not P: continue
            r=dict(text=tidy(' '.join(P)),b=PDF[l],rows=sorted(set(us)),ar=' '.join(a for n in sorted(set(us)) for a in U[n]['ar']),note='',eve='')
            _,note,eves=app_split(it['ar'])
            if re.search(COUNTS[l],' '.join(P[1:]) if len(P)>1 else '') : r['note']=note or '(count)'
            if eves:
                ns=[]
                for n in range(us[-1]+1,min(us[-1]+4,len(U))):
                    s=sig(' '.join(U[n]['ar'])); intro=[x for x in U[n-1]['tr'] if x in EVELINE]
                    if not intro: break
                    for ev in eves:
                        q=sig(ev[len('واذا امسي قال'):])
                        if sum((s-q).values())==0 and sum((q-s).values())<=max(1,.15*sum(q.values())): ns.append(tidy(' '.join(intro+para(n,ev)[:1]))); break
                if ns: r['notes']=ns
            res[i]=r
        out[l]=(PDF[l],res)
    I=depdf.items(); res={}
    for it in todo:
        i=it['id']; m=re.search(r'_H(\d+)',i)
        if not m: continue
        if i in DE_NO: log.append((PDF['de'],'de',i,DE_NO[i])); continue
        n,k=DE[i] if i in DE else (int(m.group(1)),DE.get(int(m.group(1)),[0]))
        if n not in I: continue
        B=I[n] if k=='all' else [I[n][x] for x in k]
        a=re.sub(r'(.)\1+',r'\1',skel(app_split(it['ar'])[0],True)); b=desk(' '.join(x[0] for x in B)); s=2*lcs(a,b)/max(1,len(a)+len(b))
        t=tidy(' '.join(x[1] for x in B))
        if n==207: t=t.replace('\u25a1','﴿',1).replace('\u25a1','﴾',1)          # the glyphs of the printed page
        t=t.replace('\u25a1','ﷺ')
        if s<.78 and n not in (110,146,178,179): log.append((PDF['de'],'de',i,f'letters agree only {s:.2f}')); continue
        res[i]=dict(text=t,b=PDF['de'],rows=[n]+(list(k) if k!='all' else []),ar=it['ar'],note='(count)' if re.search(COUNTS['de'],t) else '',eve='',sim=round(s,2))
    out['de']=(PDF['de'],res); return out
COUNTS={'id':r'\bkali\b','ru':r'\bраз|трижды','tr':r'\b(kere|defa)\b','de':r'[Mm]al\b|[Dd]reimal'}
