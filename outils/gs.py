import sys,zipfile,re
z=zipfile.ZipFile(sys.argv[1]); pat=re.compile(sys.argv[2].encode(),re.I)
s=set()
for n in z.namelist():
  if n.endswith('.dex'):
    for m in re.finditer(rb'[\x20-\x7e]{4,160}',z.read(n)):
      if pat.search(m.group()): s.add(m.group().decode())
print('\n'.join(sorted(s)[:int(sys.argv[3])]))
