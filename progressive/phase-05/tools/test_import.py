#!/usr/bin/env python3
import unittest,tempfile,csv,json,sqlite3,sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).parent))
from import_official_hafs import convert,validate,make_db,safe_norm,load_rows,SURAH_LENGTHS

def mini_rows():
    return [dict(sura_no=1,sura_name_ar='اسم اختباري',aya_no=n,page=1,jozz=1,line_start=1,line_end=1,aya_text_unicode='نَصٌّ تجريبيّ',aya_text_emlaey='نص تجريبي') for n in [1,2]]

class ImporterTests(unittest.TestCase):
    def test_canonical_counts(self):self.assertEqual((len(SURAH_LENGTHS),sum(SURAH_LENGTHS)),(114,6236))
    def test_normalizer_does_not_change_source(self):
        sample='إِنَّا نَصٌّ';self.assertEqual(safe_norm(sample),'انا نص');self.assertEqual(sample,'إِنَّا نَصٌّ')
    def test_fixture_requires_explicit_flag(self):
        with self.assertRaisesRegex(ValueError,'Incomplete'):validate(mini_rows())
        self.assertEqual(len(validate(mini_rows(),True)),2)
    def test_duplicate_rejected(self):
        v=mini_rows();v.append(dict(v[0]));
        with self.assertRaisesRegex(ValueError,'Duplicate'):validate(v,True)
    def test_blank_text_rejected(self):
        v=mini_rows();v[0]['aya_text_unicode']='';
        with self.assertRaisesRegex(ValueError,'Blank'):validate(v,True)
    def test_bad_surah_rejected(self):
        v=mini_rows();v[0]['sura_no']=115
        with self.assertRaisesRegex(ValueError,'Out of range'):validate(v,True)
    def test_bad_page_rejected(self):
        v=mini_rows();v[0]['page']=605
        with self.assertRaisesRegex(ValueError,'Out of range'):validate(v,True)
    def test_bad_line_rejected(self):
        v=mini_rows();v[0]['line_end']=16
        with self.assertRaisesRegex(ValueError,'Invalid line'):validate(v,True)
    def test_missing_field_rejected(self):
        v=mini_rows();del v[0]['jozz']
        with self.assertRaisesRegex(ValueError,'Missing required'):validate(v,True)
    def test_read_csv_and_json(self):
        with tempfile.TemporaryDirectory() as t:
            p=Path(t)/'sample.json';p.write_text(json.dumps(mini_rows()),encoding='utf8')
            rows,hash1,hash2=load_rows(p)
            self.assertEqual(len(rows),2);self.assertEqual(hash1,hash2)
            c=Path(t)/'sample.csv'
            with c.open('w',encoding='utf8',newline='') as f:
                w=csv.DictWriter(f,fieldnames=mini_rows()[0].keys());w.writeheader();w.writerows(mini_rows())
            self.assertEqual(len(validate(load_rows(c)[0],True)),2)
    def test_sqlite_read_write_and_fts(self):
        with tempfile.TemporaryDirectory() as t:
            p=make_db(validate(mini_rows(),True),Path(t)/'quran.sqlite',{'state':'TEST_FIXTURE_NEVER_PUBLISH'})
            con=sqlite3.connect(p)
            self.assertEqual(con.execute('PRAGMA integrity_check').fetchone()[0],'ok')
            self.assertEqual(con.execute('SELECT COUNT(*) FROM verse').fetchone()[0],2)
            self.assertEqual(con.execute('SELECT COUNT(*) FROM verse_fts WHERE verse_fts MATCH ?',('نص',)).fetchone()[0],2)
            self.assertEqual(con.execute('SELECT uthmani FROM verse WHERE aya=1').fetchone()[0], 'نَصٌّ تجريبيّ')
            con.close()
    def test_large_structural_synthetic_fixture_only(self):
        # Generates metadata-only synthetic test strings in RAM. NEVER part of release content.
        total=sum(SURAH_LENGTHS);pos=0;rows=[]
        for surah,n in enumerate(SURAH_LENGTHS,1):
            for ayah in range(1,n+1):
                pos+=1
                page=1 if pos<=7 else 2+(pos-8)*602//(total-8-1)
                juz=1+(pos-1)*29//(total-1)
                rows.append(dict(sura_no=surah,sura_name_ar='اسم اختباري',aya_no=ayah,page=page,jozz=juz,line_start=1,line_end=1,aya_text_unicode='نص اختبار فقط',aya_text_emlaey='نص اختبار فقط'))
        self.assertEqual(len(validate(rows)),6236)
        rows.pop()
        with self.assertRaisesRegex(ValueError,'Incomplete'):validate(rows)
    def test_incorrect_surah_ayah(self):
        v=mini_rows();v[0]['aya_no']=8
        with self.assertRaisesRegex(ValueError,'Out of range'):validate(v,True)

if __name__=='__main__':unittest.main(verbosity=2)
