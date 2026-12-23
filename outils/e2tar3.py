# ext4 (dans une image, a un offset) -> tar PAX avec uid/gid/mode/xattrs
import sys,struct,tarfile,io,stat,mmap
p,off=sys.argv[1],int(sys.argv[2]);f=open(p,'rb')
def rd(o,n): f.seek(off+o); return f.read(n)
sb=rd(1024,1024);bs=1024<<struct.unpack('<I',sb[24:28])[0];ipg,=struct.unpack('<I',sb[40:44]);isz,=struct.unpack('<H',sb[88:90]);inc,=struct.unpack('<I',sb[96:100]);fdb,=struct.unpack('<I',sb[20:24])
ds=struct.unpack('<H',sb[254:256])[0] if inc&0x80 else 32
def ino(n):
    g,i=divmod(n-1,ipg);d=rd((fdb+1)*bs+g*ds,ds);t,=struct.unpack('<I',d[8:12])
    if ds>=64:t|=struct.unpack('<I',d[40:44])[0]<<32
    return rd(t*bs+i*isz,isz)
def exts(b):
    m,n,_,dep=struct.unpack('<HHHH',b[:8]);assert m==0xF30A
    for k in range(n):
        e=b[12+12*k:24+12*k]
        if dep: l,lo,hi=struct.unpack('<IIH',e[:10]);yield from exts(rd((lo|hi<<32)*bs,bs))
        else:
            l,c,hi,lo=struct.unpack('<IHHI',e);z=c>32768
            yield l,(c-32768 if z else c),(None if z else lo|hi<<32)
def size(i): return struct.unpack('<I',i[4:8])[0]|struct.unpack('<I',i[108:112])[0]<<32
class Data(io.RawIOBase):
    def __init__(s,i):
        s.n=size(i);s.p=0;fl,=struct.unpack('<I',i[32:36]);s.inl=None
        if fl&0x10000000: s.inl=(i[40:100]+dict(xat(i,True)).get('system.data',b''))[:s.n]
        elif fl&0x80000: s.e=sorted(exts(i[40:100]))
        elif s.n==0: s.e=[]
        else:
            s.e=[];per=bs//4
            def ptr(b,lv,l):
                if lv==0:
                    if b: s.e.append((l,1,b))
                    return
                if b:
                    for k,x in enumerate(struct.unpack(f'<{per}I',rd(b*bs,bs))): ptr(x,lv-1,l+k*per**(lv-1))
            B=struct.unpack('<15I',i[40:100])
            for k in range(12): ptr(B[k],0,k)
            ptr(B[12],1,12);ptr(B[13],2,12+per);ptr(B[14],3,12+per+per*per);s.e.sort()
    def read(s,n=-1):
        n=min(n if n>=0 else s.n,s.n-s.p)
        if n<=0:return b''
        if s.inl is not None: r=s.inl[s.p:s.p+n];s.p+=n;return r
        out=[];
        while n:
            l=s.p//bs;h=None
            import bisect
            k=bisect.bisect_right(s.e,(l,1<<40,1<<60))-1
            if k>=0 and s.e[k][0]<=l<s.e[k][0]+s.e[k][1]:
                a,c,b=s.e[k];o=s.p-a*bs;m=min(n,c*bs-o);out.append(rd(b*bs+o,m) if b is not None else bytes(m))
            else:
                nx=s.e[k+1][0]*bs if k+1<len(s.e) else s.n;m=min(n,nx-s.p);out.append(bytes(m))
            s.p+=m;n-=m
        return b''.join(out)
PF={1:'user.',2:'system.posix_acl_access',3:'system.posix_acl_default',4:'trusted.',6:'security.',7:'system.'}
def ents(b,o,base):
    while o+16<=len(b) and b[o]|b[o+1]:
        nl,ix,vo,vi,vs,_=struct.unpack('<BBHIII',b[o:o+16]);yield PF[ix]+b[o+16:o+16+nl].decode(),b[base+vo:base+vo+vs];o+=(16+nl+3)&~3
def xat(i,raw=False):
    r=[];ex=struct.unpack('<H',i[128:130])[0] if isz>128 else 0;o=128+ex
    if ex and i[o:o+4]==b'\0\0\x02\xea': r+=ents(i,o+4,o+4)
    a=struct.unpack('<I',i[104:108])[0]|struct.unpack('<H',i[118:120])[0]<<32
    if a: b=rd(a*bs,bs);r+=ents(b,32,0)
    return r if raw else [x for x in r if x[0]!='system.data']
def ls(i):
    b=Data(i).read();o=0
    while o<len(b):
        n,rl,nl=struct.unpack('<IHB',b[o:o+7])
        if rl<8:break
        if n:
            nm=b[o+8:o+8+nl]
            if nm not in(b'.',b'..'): yield nm.decode(),n
        o+=rl
import os
OV={}
for a in sys.argv[3:]:
    k,v=a.split('=',1);OV[k]=open(v,'rb').read()
ADD=[k for k in OV]
T=tarfile.open(fileobj=sys.stdout.buffer,mode='w|',format=tarfile.PAX_FORMAT,bufsize=1<<20);seen={};cnt=[0,0,0]
def emit(path,n):
    i=ino(n);m,=struct.unpack('<H',i[:2]);t=tarfile.TarInfo(path or '.');t.mode=m&0o7777
    t.uid=struct.unpack('<H',i[2:4])[0]|struct.unpack('<H',i[120:122])[0]<<16;t.gid=struct.unpack('<H',i[24:26])[0]|struct.unpack('<H',i[122:124])[0]<<16;t.mtime=1230768000
    for k,v in xat(i): t.pax_headers['SCHILY.xattr.'+k]=v.decode('utf-8','surrogateescape')
    if 'SCHILY.xattr.security.selinux' not in t.pax_headers: cnt[2]+=1
    cnt[0]+=1;k=stat.S_IFMT(m)
    if k==stat.S_IFDIR:
        t.type=tarfile.DIRTYPE;T.addfile(t)
        for nm,c in sorted(ls(i)):
            if not path and nm=='lost+found':continue
            emit((path+'/' if path else '')+nm,c)
            last=t
        for q in list(ADD):
            if os.path.dirname(q)==path and not any(nm==os.path.basename(q) for nm,_ in ls(i)):
                c=next((c for nm,c in sorted(ls(i)) if nm.endswith('.rc')),None) or next(c for nm,c in sorted(ls(i)) if nm.endswith('.xml') or nm.endswith('.conf'));u=tarfile.TarInfo(q);u.mode=0o644;u.mtime=1230768000;u.size=len(OV[q])
                for kk,vv in xat(ino(c)): u.pax_headers['SCHILY.xattr.'+kk]=vv.decode('utf-8','surrogateescape')
                T.addfile(u,io.BytesIO(OV[q]));ADD.remove(q);print('ajoute',q,u.pax_headers,file=sys.stderr)
    elif k==stat.S_IFLNK:
        z=size(i);t.type=tarfile.SYMTYPE;t.linkname=(i[40:40+z] if z<60 else Data(i).read()).decode();T.addfile(t)
    elif k==stat.S_IFREG:
        if path in OV:
            ADD.remove(path);t.size=len(OV[path]);T.addfile(t,io.BytesIO(OV[path]));print('remplace',path,file=sys.stderr);return
        if n in seen: t.type=tarfile.LNKTYPE;t.linkname=seen[n];T.addfile(t);return
        seen[n]=path;d=Data(i);t.size=d.n;cnt[1]+=d.n;T.addfile(t,d)
    else: print('special',path,oct(m),file=sys.stderr)
sys.setrecursionlimit(5000);emit('',2);
for q in list(ADD):   # nouveaux dossiers
    dd=os.path.dirname(q)
    for nm,l in((dd,None),(q,OV[q])):
        u=tarfile.TarInfo(nm);u.mtime=1230768000;u.pax_headers['SCHILY.xattr.security.selinux']=os.environ.get('LBL','u:object_r:system_file:s0')+'\0'
        if l is None: u.type=tarfile.DIRTYPE;u.mode=0o755;T.addfile(u)
        else: u.mode=0o644;u.size=len(l);T.addfile(u,io.BytesIO(l))
    ADD.remove(q);print('ajoute dossier',q,file=sys.stderr)
T.close();assert not ADD,ADD
print('fichiers',cnt[0],'octets',cnt[1],'sans_selinux',cnt[2],file=sys.stderr)
