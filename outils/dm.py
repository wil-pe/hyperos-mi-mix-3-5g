import sys,zipfile
sys.path.insert(0,'py/ag')
from androguard.core.bytecodes import dvm
import re
z=zipfile.ZipFile(sys.argv[1]); cl=sys.argv[2]; ms=sys.argv[3].split(',')
for n in z.namelist():
  if not n.endswith('.dex'): continue
  b=z.read(n)
  if cl.encode() not in b: continue
  d=dvm.DalvikVMFormat(b)
  for c in d.get_classes():
    if c.get_name()!='L'+cl+';': continue
    for m in c.get_methods():
      if ms!=['*'] and m.get_name() not in ms: 
        if ms==['?']: print(m.get_name(),m.get_descriptor())
        continue
      print('#####',m.get_name(),m.get_descriptor()); o=0
      if not m.get_code(): continue
      for i in m.get_instructions():
        print('%4x %s %s'%(o,i.get_name(),i.get_output(o))); o+=i.get_length()
