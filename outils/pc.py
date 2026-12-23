import sys
def parse(f):
    for n,l in enumerate(open(f)):
        s=l.split('#')[0].split()
        if len(s)>=2: yield n,s[0],('exact' if 'exact' in s[2:3] else 'prefix'),s[1],l.rstrip()
seen={};bad=[]
for f in('pc/1plat','pc/2ext','pc/3prod','pc/4vendor','pc/5odm'):
    try: E=list(parse(f))
    except FileNotFoundError: continue
    for n,k,t,c,l in E:
        if (k,t) in seen: bad.append((f,n,k,t,c,seen[(k,t)]))
        else: seen[(k,t)]=(f,c)
for b in bad: print(b)
drop={b[1] for b in bad if b[0]=='pc/4vendor'}
L=open('pc/4vendor').read().split('\n');open('new/vendor_property_contexts','w').write('\n'.join(x for i,x in enumerate(L) if i not in drop))
print('retires',len(drop),'autres',[b for b in bad if b[0]!='pc/4vendor'])
# contextes : types connus de la politique
import re,glob
T=set()
for g in glob.glob('se/hos/*.cil')+['new/vendor_sepolicy.cil','se/los/plat_pub_versioned.cil']: T|=set(re.findall(r'^\((?:type|typealias) (\S+)\)',open(g).read(),re.M))
for (k,t),(f,c) in seen.items():
    ty=c.split(':')[2]
    if ty not in T: print('type inconnu',f,k,c)
