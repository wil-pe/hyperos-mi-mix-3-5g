import os,struct,zlib,zipfile,gzip,hashlib,io,re,sys
H=os.environ['HOME'];b=zipfile.ZipFile(H+'/mnt/MIUIPROJECT/lineage-23.zip').read('boot.img')
ks,ka,rs,ra,ss,sa,ta,pg,hv=struct.unpack('<9I',b[8:44]);p=lambda x:(x+pg-1)//pg*pg
k=b[pg:pg+ks];r=b[pg+p(ks):pg+p(ks)+rs]
o=zlib.decompressobj(31);raw=o.decompress(k);tail=o.unused_data;print('image',len(raw),'dtb',len(tail),tail[:4].hex())
old=b'4.14.356-inkypen-v3+';new=b'5.4.186-inkypen-v3+'
for m in re.finditer(re.escape(old),raw): print(hex(m.start()),raw[m.start()-14:m.end()+18])
n=0;R=bytearray(raw)
for m in re.finditer(re.escape(old)+b'\0',raw):   # uniquement la chaine uts (precedee de zeros)
    if raw[m.start()-1]==0: R[m.start():m.end()]=new+b'\0\0';n+=1
print('remplacements',n);assert n==1
kk=gzip.compress(bytes(R),9,mtime=0)+tail
# ramdisk : nouveau fstab
rd=zlib.decompressobj(31).decompress(r)
F=open('new/fstab.boot','rb').read();out=bytearray();i=0
while True:
    h=rd[i:i+110];assert h[:6]==b'070701';f=[int(h[6+8*j:14+8*j],16) for j in range(13)];nl,fs=f[11],f[6]
    nm=rd[i+110:i+110+nl-1].decode();ds=(i+110+nl+3)&~3;d=rd[ds:ds+fs];i=(ds+fs+3)&~3
    if nm.endswith('etc/fstab.qcom'): d=F;print('fstab',nm)
    f[6]=len(d);e=b'070701'+b''.join(b'%08X'%x for x in f)+nm.encode()+b'\0';e+=bytes(-len(e)%4)+d;e+=bytes(-len(e)%4);out+=e
    if nm=='TRAILER!!!':break
rr=gzip.compress(bytes(out),9,mtime=0)
hd=bytearray(b[:pg]);hd[8:12]=struct.pack('<I',len(kk));hd[16:20]=struct.pack('<I',len(rr))
s=hashlib.sha1()
for x in(kk,rr,b''): s.update(x);s.update(struct.pack('<I',len(x)))
hd[576:608]=s.digest()+bytes(12)
q=lambda x:x+bytes(-len(x)%pg);img=bytes(hd)+q(kk)+q(rr);print('total',len(img));assert len(img)<134217728
open('out/boot.img','wb').write(img)
