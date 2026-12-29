import re,json
S='/tmp/claude-0/s/199797892659/scratchpad/'
exec(open(S+'tajold/fix.py').read().split("ex=json.load")[0].replace("s=open","s=open"))
exec(open(S+'tajold/fix.py').read().split("gkeys=[k for")[0].split("ex=json.load")[0])
src=open(S+'tajold/fix.py').read()
exec(src[src.index('def word_span'):src.index('for k in gkeys')])
q=json.load(open(S+'tajdata/qpc-hafs-tajweed.json'))
e=json.load(open(S+'tajcmp/ex3.json'))
for x in e["('n', 'W--')"]:
    k=x.split()[0];cls=re.match(r"<rule class=['\"]?([a-z_]+)",q[k]['text'])[1]
    rep='class="r rd" title="إدغام بغنّة"' if cls=='idgham_ghunnah' else 'class="r rS" title="إدغام شفوي"'
    edit(k,lambda t:t.replace('class="r rn" title="غنّة"',rep,1))
# style + legend row + decision text
s=s.replace('.mushaf .rn,.mushaf .rk,','.mushaf .rS,.mushaf .rn,.mushaf .rk,',1)
s=s.replace('.split .rk{','.split .rS{color:#2E7D32}.split .rk{',1)
i=s.index('<b>إخفاء شفوي</b>');tr0=s.rindex('<tr>',0,i);tr1=s.index('</tr>',i)+5
row=s[tr0:tr1]
new=re.sub(r'<b>إخفاء شفوي</b> <code>m</code>','<b>إدغام شفوي</b> <code>S</code>',row)
new=new.replace('ميم ساكنة بعدها باء، تُخفى مع غنّة.','ميم ساكنة بعدها ميم، تدخل فيها مع غنّة.')
new=re.sub(r'<td class="num">[^<]*</td>','<td class="num">١٦٥٧</td>',new)
assert new!=row
s=s[:tr1]+new+s[tr1:]
old='والنون أو الميم المشدّدة بعده تُلوَّن «غنّة» (مِن نَّفۡسࣲ، هُدࣰى مِّن). في الإدغام الشفوي (لَهُم مَّا) لا تُلوَّن الميم الأولى، وتُلوَّن الميم المشدّدة غنّة.'
assert old in s
s=s.replace(old,'والحرف المشدّد بعده يُلوَّن «إدغام بغنّة» أيضًا (هُدࣰى مِّن)، كما في مصحف مجمع الملك فهد. في الإدغام الشفوي (لَهُم مَّا) تُلوَّن الميم المشدّدة «إدغام شفوي».')
open(S+'tajold/index.html','w',encoding='utf-8').write(s)
print('ok')
