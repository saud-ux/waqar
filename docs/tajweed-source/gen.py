import json,re,sqlite3,base64,sys
S='/tmp/claude-0/s/199797892659/scratchpad/'
R='/home/user/waqar/progressive/phase-08/WaqarXcodeStarter/App/Resources/Quran/'
d={v['id']:v for v in json.load(open(S+'tajdata/qpc-hafs-tajweed.json')).values()}
c=sqlite3.connect(R+'waqar_madinah_1421.sqlite')
names=json.load(open(sys.argv[1])) if len(sys.argv)>1 else {}
PAGES=[1,2,187,348]
out={}
for p in PAGES:
    lines=[]
    for ln,kind,cen,surah,fw,lw in c.execute('select line,kind,centered,surah,first_word,last_word from line where page=? order by line',(p,)):
        L={'k':kind,'c':cen}
        if kind=='ayah': L['w']=[[i,d[i]['location'],d[i]['text']] for i in range(fw,lw+1)]
        elif kind=='surah_name': L['s']=surah
        lines.append(L)
    out[p]=lines
font=base64.b64encode(open(R+'kfgqpc_hafs_v30.ttf','rb').read()).decode()
tpl=open(S+'tajdemo/template.html',encoding='utf-8').read()
html=tpl.replace('/*DATA*/',json.dumps(out,ensure_ascii=False)).replace('FONTB64',font)
open(S+'tajdemo/index.html','w',encoding='utf-8').write(html)
print(len(html))
