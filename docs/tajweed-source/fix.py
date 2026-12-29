import re,json
S='/tmp/claude-0/s/199797892659/scratchpad/'
s=open(S+'tajold/index.html',encoding='utf-8').read()
ex=json.load(open(S+'tajcmp/ex.json'))
gkeys=[k for k,_ in ex['only Waqar: g']]
def word_span(s,key):
    a,i=key.rsplit(':',1)
    m=re.search(f'<span class="w" data-k="{a}" data-i="{i}">',s)
    st=m.end();d=1;j=st
    while d:
        o=s.find('<span',j);c=s.find('</span>',j)
        if o!=-1 and o<c:d+=1;j=o+5
        else:d-=1;j=c+7
    return st,j-7
def edit(key,fn):
    global s
    a,b=word_span(s,key);new=fn(s[a:b]);assert new!=s[a:b],key;s=s[:a]+new+s[b:]
for k in gkeys: edit(k,lambda t:re.sub(r'<span class="r rg"[^>]*>([^<]*)</span>',r'\1',t))
edit('67:20:5',lambda t:re.sub(r'<span class="r rk"[^>]*>([^<]*)</span>',r'\1',t))
edit('2:18:1',lambda t:t.replace('class="r rn" title="غنّة"','class="r rb" title="إقلاب"'))
old='همزة الوصل ٱ رمادية في كل موضع حتى أول الآية (كما في التصميم المعتمد)، مع أنها تُنطق عند الابتداء بها.'
assert old in s
s=s.replace(old,'همزة الوصل ٱ رمادية في وسط الآية، وفي أول الآية بلا لون لأنها تُنطق عند الابتداء بها (كما في مصحف مجمع الملك فهد).')
open(S+'tajold/index.html','w',encoding='utf-8').write(s)
print(len(gkeys),'g words fixed')
