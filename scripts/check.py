import json,sys,copy,unittest

def expected(token,request,vc,added=False):
    rows={'kv':[{'id':'bill','value':token,'qty':3},{'id':'draft','value':token+'-draft','qty':1}]}
    if vc==4: rows['audit']=[{'id':'return','value':token+'-new','returnVersion':2}] if added else []
    return dict(request=request,vc=vc,schema=1 if vc==2 else 2,rows=rows,local=token,origin='https://appassets.androidplatform.net')
def match(actual,want):
    return json.dumps(actual,sort_keys=True,separators=(',',':'))==json.dumps(want,sort_keys=True,separators=(',',':'))
class Tests(unittest.TestCase):
    def test_clean(self):
        for v,a in [(2,False),(4,False),(4,True)]:
            e=expected('a'*32,'b'*32,v,a);self.assertTrue(match(copy.deepcopy(e),e))
    def test_mutations(self):
        e=expected('a'*32,'b'*32,4,True)
        changes=[lambda x:x['rows']['kv'].pop(),lambda x:x['rows']['kv'][0].update(value='regenerated'),lambda x:x['rows']['kv'][0].update(qty=4),lambda x:x['rows']['kv'].append(x['rows']['kv'][0]),lambda x:x['rows']['audit'].clear(),lambda x:x.update(request='stale'),lambda x:x.update(vc=2),lambda x:x.update(schema=1),lambda x:x.update(local=None),lambda x:x.update(origin='https://other.invalid'),lambda x:x.update(error='unexpected'),lambda x:x['rows']['audit'][0].update(returnVersion=1)]
        for i,f in enumerate(changes):
            with self.subTest(i=i):
                a=copy.deepcopy(e);f(a);self.assertFalse(match(a,e))
if __name__=='__main__':
    if sys.argv[1:]==['--selftest']: unittest.main(argv=[sys.argv[0]],verbosity=2)
    else:
        path,token,request,vc,added=sys.argv[1:];a=json.load(open(path));e=expected(token,request,int(vc),added=='1');sys.exit(0 if match(a,e) else 1)
