"""Patch du service composer 2.4 : ignore une commande inconnue au lieu de jeter toute l'image.
Usage : composer_patch.py android.hardware.graphics.composer@2.4-service sortie
Le decalage 0x1760c vaut pour la compilation LineageOS 23 andromeda utilisee ici ; l'assertion protege les autres."""
import struct, sys
d = bytearray(open(sys.argv[1], 'rb').read()); o = 0x1760c
assert struct.unpack('<I', d[o:o+4])[0] == 0x360006e0, 'binaire different : retrouver le tbz avant "failed to parse command"'
d[o:o+4] = struct.pack('<I', 0xd503201f)  # nop
open(sys.argv[2], 'wb').write(d)
