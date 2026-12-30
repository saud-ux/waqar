exec(open('modes.py').read().split("for i,(t,d,S)")[0])
css=css.replace('width:1180px','width:794px')
S=[('1. ضباب أبيض','غيوم وجبال وأشجار في الضباب',{'n':'waqar_name_52.webp|center 56%|33|33','h':'waqar_name_21.webp|center 14%|8c|73','v':'waqar_name_54.webp|center 22%|80|80'}),
('2. رمل وبحر','ألوان دافئة قريبة من لون الصفحة',{'n':'waqar_name_06.webp|center 48%|40|66','h':'waqar_name_16.webp|100% 34%/190%|73|73','v':'04-palm-wall.jpg|0 48%/135%|26|26'}),
('3. سماء الصباح','وردي وأزرق هادئ',{'n':'waqar_name_45.webp|center 14%|8c|8c','h':'waqar_name_48.webp|center 36%|73|80','v':'waqar_name_57.webp|center 4%|a6|b3'}),
('4. جدار وظل','جدار فاتح وظل النبات',{'n':'20-wall-shadow.jpg|0 11%/128%|73|73','h':'04-palm-wall.jpg|0 30%/125%|1a|1a','v':'22-gold-arch.jpg|center 44%|1a|1a'})]
for i in(0,1):
    b=''.join(ph('L',t,s,'').replace('</h3>',f'</h3><p style="text-align:center;color:#fff;font-size:13px;margin:-6px 0 12px">{d}</p>',1) for t,d,s in S[i*2:i*2+2])
    open(f't{i+1}.html','w').write(f'<!DOCTYPE html><html dir=rtl lang=ar><meta charset=utf-8><style>{css}</style><body><div class=g>{b}</div><script>{js}</script>')
