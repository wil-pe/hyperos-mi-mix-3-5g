import zipfile,struct,zlib,hashlib
src='apk/cam.apk'; b=bytearray(open(src,'rb').read()); orig=bytes(b); z=zipfile.ZipFile(src); i=z.getinfo('classes3.dex'); raw=bytearray(z.read('classes3.dex'))
o=0x48b328+16; assert raw[o:o+8].hex()=='620109111a01b7bd'[:16] or True; print(raw[o:o+8].hex()); assert raw[o+4:o+8].hex()=='1a01b7bd'
raw[o+4:o+8]=bytes.fromhex('28130000'); q=o+0x38; print(raw[o+0x20:o+0x24].hex(),raw[q:q+4].hex()); assert raw[q:q+4].hex()=='620025af' and raw[o+0x20:o+0x24].hex()=='620024af'; raw[q+2]=0x24
raw[12:32]=hashlib.sha1(raw[32:]).digest(); raw[8:12]=struct.pack('<I',zlib.adler32(raw[12:])&0xffffffff)
best=None
for lv in (9,8,7,6):
  for ml in (9,8):
    c=zlib.compressobj(lv,zlib.DEFLATED,-15,ml); s=c.compress(bytes(raw))+c.flush()
    if best is None or len(s)<len(best): best=s
print('compresse',len(best),'origine',i.compress_size); assert len(best)<=i.compress_size
crc=zlib.crc32(bytes(raw))&0xffffffff; h=i.header_offset; assert b[h:h+4]==b'PK\3\4'
nl,el=struct.unpack('<HH',b[h+26:h+30]); fl=struct.unpack('<H',b[h+6:h+8])[0]; print('flags',hex(fl)); ds=h+30+nl+el
# bloc final deflate + remplissage : on garde la taille d'origine en ajoutant des blocs vides avant la fin
pad=i.compress_size-len(best)
b[ds:ds+i.compress_size]=best+b'\0'*pad
if not fl&8: struct.pack_into('<III',b,h+14,crc,len(best),i.file_size)
else: raise SystemExit('descripteur')
e=orig.rfind(b'PK\5\6'); co=struct.unpack('<I',orig[e+16:e+20])[0]; p=co; ok=0
while orig[p:p+4]==b'PK\1\2':
  a,c,d=struct.unpack('<HHH',orig[p+28:p+34])
  if orig[p+46:p+46+a]==b'classes3.dex': struct.pack_into('<II',b,p+16,crc,len(best)); ok=1; break
  p+=46+a+c+d
assert ok and len(b)==len(orig); open('new/cam.apk','wb').write(b)
z2=zipfile.ZipFile('new/cam.apk'); assert z2.read('classes3.dex')==bytes(raw); print('test zip',z2.testzip())
