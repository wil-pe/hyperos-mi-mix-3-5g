import sys,zipfile
sys.path.insert(0,'py/ag')
from androguard.core.bytecodes import dvm
z=zipfile.ZipFile(sys.argv[1]); pats=sys.argv[2].split('~')
for n in z.namelist():
  if not n.endswith('.dex') or '/' in n: continue
  b=z.read(n)
  if not any(p.strip("'").encode() in b for p in pats): continue
  d=dvm.DalvikVMFormat(b)
  for m in d.get_methods():
    c=m.get_code()
    if not c: continue
    for i in m.get_instructions():
      nm=i.get_name()
      if nm.startswith('const-string') or nm.startswith('invoke') or nm.startswith('sget'):
        o=i.get_output()
        for p in pats:
          if p in o: print(n,m.get_class_name(),m.get_name(),m.get_descriptor(),'|',nm,o[-140:])
