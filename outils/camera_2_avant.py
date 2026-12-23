import zipfile,struct,zlib,hashlib,sys,warnings
sys.path.insert(0,'py/ag'); warnings.filterwarnings('ignore')
from androguard.core.bytecodes import dvm
src='new/cam_v2.apk'; b=bytearray(open(src,'rb').read()); L0=len(b); z=zipfile.ZipFile(src); N='classes2.dex'; i=z.getinfo(N); raw=bytearray(z.read(N))
off=None
for c in dvm.DalvikVMFormat(bytes(raw)).get_classes():
  if c.get_name()=='Lf7/e;':
    for m in c.get_methods():
      if m.get_name()=='k' and m.get_descriptor()=='()I': off=m.get_code_off()
o=off+16+0x2e; print(raw[o:o+6].hex()); assert raw[o]==0x6e and raw[o+1]>>4==3 and raw[o+4:o+6].hex()=='3002'
raw[o+5]=0x03
raw[12:32]=hashlib.sha1(raw[32:]).digest(); raw[8:12]=struct.pack('<I',zlib.adler32(raw[12:])&0xffffffff)
best=min((lambda c:c.compress(bytes(raw))+c.flush())(zlib.compressobj(lv,8,-15,ml)) for lv in (9,) for ml in (9,8)) if False else None
for ml in (9,8):
  c=zlib.compressobj(9,8,-15,ml); s=c.compress(bytes(raw))+c.flush(); best=s if best is None or len(s)<len(best) else best
print(len(best),i.compress_size); assert len(best)<=i.compress_size
crc=zlib.crc32(bytes(raw))&0xffffffff; h=i.header_offset; nl,el=struct.unpack('<HH',b[h+26:h+30]); assert not struct.unpack('<H',b[h+6:h+8])[0]&8; ds=h+30+nl+el
b[ds:ds+i.compress_size]=best+b'\0'*(i.compress_size-len(best)); struct.pack_into('<III',b,h+14,crc,len(best),i.file_size)
e=b.rfind(b'PK\5\6'); p=struct.unpack('<I',b[e+16:e+20])[0]
while b[p:p+4]==b'PK\1\2':
  a,cc,d=struct.unpack('<HHH',b[p+28:p+34])
  if b[p+46:p+46+a]==N.encode(): struct.pack_into('<II',b,p+16,crc,len(best)); break
  p+=46+a+cc+d
else: raise SystemExit('?')
assert len(b)==L0; open('new/cam.apk','wb').write(b); print('zip',zipfile.ZipFile('new/cam.apk').testzip())
