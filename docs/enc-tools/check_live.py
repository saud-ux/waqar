import json,hashlib,subprocess,concurrent.futures as c
B='https://pub-b65956e3c4e0418b9abaa394bc1072b8.r2.dev/enc/'
I=json.load(open('enc/index.json'));L=[x for k in('meanings','tafsirs','adhkar','names') for x in I[k]]
def f(x):
  for _ in range(3):
    d=subprocess.run(['curl','-s','-m','60',B+x['file']],capture_output=True).stdout
    if len(d)==x['bytes'] and hashlib.sha256(d).hexdigest()==x['sha256']: return None
  return x['file'],len(d)
with c.ThreadPoolExecutor(8) as e: bad=[r for r in e.map(f,L) if r]
print(len(L),'bad',bad[:5],len(bad))
