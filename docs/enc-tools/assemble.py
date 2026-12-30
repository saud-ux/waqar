import json,os,shutil,hashlib,gzip
P='publish/enc';shutil.rmtree('publish',ignore_errors=True);os.makedirs(P)
L=lambda f,k:(lambda d:d if isinstance(d,list) else d[k])(json.load(open(f)))
I={'format':1,'made':'2026-12-29','meanings':L('meanings/out/index-meanings.json','meanings'),'tafsirs':L('meanings/out/index-tafsirs.json','tafsirs'),'adhkar':L('adhkar/index-adhkar.json','adhkar'),'names':L('names/index-names.json','names')}
src={'meanings':'meanings/out/','tafsirs':'meanings/out/','adhkar':'adhkar/out/','names':'names/'}
bad=0;tot=0
for k,b in src.items():
  for x in I[k]:
    s=b+(os.path.basename(x['file']) if k=='adhkar' else x['file']);d=open(s,'rb').read();tot+=len(d)
    j=json.loads(gzip.decompress(d))
    if len(d)!=x['bytes'] or hashlib.sha256(d).hexdigest()!=x['sha256'] or d[3]!=0: bad+=1;print('BAD',s)
    os.makedirs(os.path.dirname(f"{P}/{x['file']}"),exist_ok=True);open(f"{P}/{x['file']}",'wb').write(d)
  print(k,len(I[k]),len({x['language'] for x in I[k]}))
json.dump(I,open(P+'/index.json','w'),ensure_ascii=False,separators=(',',':'))
print('bad',bad,'MB',round(tot/1e6,1),'index KB',os.path.getsize(P+'/index.json')//1024)
