# HyperOS 4 : vold demande des cles de stockage "wrapped" avec la seule etiquette STORAGE_KEY (0x700002d2).
# La zone securisee Qualcomm de 2019 attend FBE_ICE (0x70003f49). Une instruction change : mov w9,#0x2d2 -> mov w9,#0x3f49
# Usage : python3 -I vold_fbe.py vold vold.corrige      (decalage propre a HyperOS 4.0.0.5.XOBCNXM)
import sys
b=bytearray(open(sys.argv[1],'rb').read()); o=0x51ca8
assert b[o:o+4]==bytes.fromhex('495a8052'),'autre version de vold : decalage a retrouver'
b[o:o+4]=bytes.fromhex('29e98752'); open(sys.argv[2],'wb').write(b); print('corrige')
