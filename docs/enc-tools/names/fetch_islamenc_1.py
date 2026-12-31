import sys,re
sys.path.insert(0,'/tmp/claude-0/s/090231742991/scratchpad/enc16/names')
from fetch import *
L='ar bs sq am my prs ka gu ha ku kmr lt mk mg mos ne ps ro si sw vi wo de'.split()
for l in L:
    pages=many([f'https://islamenc.com/{l}/enc/104'+(f'?page={p}' if p>1 else '') for p in range(1,4 if l=='de' else 8)])
    ids=sorted({c for t in pages.values() for c in re.findall(rf'/{l}/enc/104/card/(\d+)',t)},key=int)
    if l!='de':
        try: many([f'https://islamenc.com/{l}/enc/104/card/{c}' for c in ids])
        except Exception as e: print('ERR',l,e,flush=True)
    print(l,len(ids),flush=True)
print('DONE')
