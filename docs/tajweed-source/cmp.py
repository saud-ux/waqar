import re,json,html,collections,sys
S='/tmp/claude-0/s/199797892659/scratchpad/'
a=open(S+'tajold/clean.html',encoding='utf-8').read()
q=json.load(open(S+'tajdata/qpc-hafs-tajweed.json'))
M={'madda_necessary':'L','madda_obligatory_mottasel':'W','madda_obligatory_monfasel':'W','madda_permissible':'J',
'ghunnah':'n','ikhafa':'k','idgham_ghunnah':'d','iqlab':'b','ikhafa_shafawi':'m','qalaqah':'q','idgham_wo_ghunnah':'x',
'ham_wasl':'g','laam_shamsiyah':'g','slnt':'g','idgham_mutajanisayn':'g','idgham_mutaqaribayn':'g','idgham_shafawi':'S','madda_normal':None}
# parse artifact words (nested spans): find each <span class="w" ...> ... balanced
words={}
for m in re.finditer(r'<span class="w" data-k="(\d+):(\d+)" data-i="(\d+)">',a):
    i=m.end();depth=1;j=i
    while depth:
        o=a.find('<span',j);c=a.find('</span>',j)
        if o!=-1 and o<c: depth+=1;j=o+5
        else: depth-=1;j=c+7
    inner=a[i:j-7]
    segs=re.findall(r'<span class="r r(\w)"[^>]*>([^<]*)</span>',inner)
    words[f'{m[1]}:{m[2]}:{m[3]}']=(html.unescape(re.sub('<[^>]+>','',inner)),segs)
print('artifact words',len(words))
def qsegs(t): return [(M[c],x) for c,x in re.findall(r'<rule class=([a-z_]+)>([^<]*)</rule>',t) if M.get(c)]
diff=collections.Counter();rows=[];txtdiff=0
for k,(txt,segs) in words.items():
    if k not in q: rows.append((k,'missing in QPC'));continue
    qt=q[k]['text'];qtxt=re.sub('<[^>]+>','',qt)
    if qtxt!=txt: txtdiff+=1
    A=collections.Counter(c for c,_ in segs if c!='t');Q=collections.Counter(c for c,_ in qsegs(qt))
    # artifact rule: shafawi -> first meem uncoloured, second meem ghunnah; QPC 'S' marks the first meem
    Q.pop('S',None)
    if A!=Q:
        for c in set(A)|set(Q):
            if A[c]!=Q[c]: diff[(c,'art>qpc' if A[c]>Q[c] else 'qpc>art')]+=1
        rows.append((k,txt,dict(A),dict(Q),qt))
print('text differs',txtdiff,'words with rule diff',len(rows))
for x,v in sorted(diff.items(),key=lambda z:-z[1]): print(x,v)
json.dump(rows,open('rows.json','w'),ensure_ascii=False,indent=0)
