<div align="center">

[English](technical.md) · **Français** · [Español](tecnico.es.md)

</div>

# Sous le capot

[← Retour au projet](../README.fr.md)

Comment un téléphone de 2019 au noyau 4.14 se retrouve sous Android 17. Tout ce qui suit a été observé sur un seul téléphone, un Mi MIX 3 5G (`andromeda`, Snapdragon 855). Les décalages ne valent que pour les versions citées.

## 1. Qui fournit quoi

| Partition | Origine | Format | Taille |
|---|---|---|---:|
| `system` | Portage HyperOS 4, `vold` corrigé | erofs | 816 Mio |
| `system_ext` | Portage HyperOS 4, plus les applis Xiaomi de la 3.1 | erofs | 1 025 Mio |
| `product` | Portage HyperOS 4, intact | ext4 | 2 993 Mio |
| `vendor` | LineageOS 23, corrigé | erofs | 535 Mio |
| `odm` | LineageOS 23 | | 1,6 Mio |
| `mi_ext` | Portage HyperOS 4, profil de l'appareil ajouté | ext4 | 3,4 Mio |
| `boot` | Noyau compilé pour ce projet | | 21 Mio |

La règle qui fait tenir l'ensemble : la moitié haute (framework, applis) vient d'HyperOS, et tout ce qui parle au matériel vient de LineageOS. La plupart des pannes se trouvent sur cette frontière.

## 2. Un noyau qui ment, mais pas à tout le monde

Android 17 lit `uname` et en déduit ce que le noyau sait faire. Celui-ci annonce 4.14, alors que son code eBPF (vérificateur, ring buffer, BTF) a été porté au niveau du 5.10 par son mainteneur. La capacité est là. Seul le numéro est faux.

Mentir à tout le monde ne marche pas : certains services natifs comptent sur la valeur de base. La réponse dépend donc de qui demande.

```c
static void hos_fake_release(struct new_utsname *u)
{
	static const char * const native[] = { "bpfloader", "netbpfload", "uprobestats", "netd" };
	bool match = from_kuid(&init_user_ns, current_uid()) >= 1000;
	/* ... */
	if (match)
		strlcpy(u->release, "5.10.357", sizeof(u->release));
}
```

Envie d'aller plus haut ? 5.15 est un piège. Le chargeur choisit alors `bind4_inet4_bind_5_15_t`, que ce vérificateur rejette.

Correctif complet : [`hyperos4/noyau.patch`](../hyperos4/noyau.patch).

## 3. Des règles qui font planter le noyau

Les règles SELinux d'Android 17 contiennent des permissions étendues pour les messages netlink (`nlmsg`). En 4.14, `services_compute_xperms_decision()` ne connaît que les ioctl, et son dernier `else` est un `BUG()`. Une règle venue du futur suffit à arrêter la machine.

Le correctif ignore les règles d'un genre inconnu. Une vérification d'ioctl n'en a jamais besoin.

## 4. Une instruction pour garder les données

Le premier démarrage d'HyperOS 4 a fini en recovery avec `enablefilecrypto_failed`, et la proposition de tout effacer.

`/data` est chiffré avec des clés enveloppées par le matériel. Pour en créer une, `vold` demande à la zone sécurisée une clé portant une étiquette. HyperOS 4 envoie l'étiquette standard d'Android, `STORAGE_KEY`. La zone sécurisée de ce téléphone date de 2019 et ne connaît que celle de Qualcomm, `FBE_ICE`. Les deux sont des booléens : changer le numéro suffit.

```asm
; system/bin/vold, HyperOS 4.0.0.5.XOBCNXM, 0x51ca8
- 49 5a 80 52    mov  w9, #0x2d2     ; Tag::STORAGE_KEY  0x700002d2
+ 29 e9 87 52    mov  w9, #0x3f49    ; Tag::FBE_ICE      0x70003f49
```

Le passage de la 3.1 à la 4 s'est alors fait comme une mise à jour, applis et réglages compris. Il fallait aussi que les deux portages partagent les mêmes clés de signature et les mêmes réglages de chiffrement. Ne le supposez pas pour d'autres ROM, et copiez d'abord la partition `metadata`.

Outil : [`outils/vold_fbe.py`](../outils/vold_fbe.py).

## 5. Le logo figé

Sous HyperOS 3.1, le système tournait derrière un logo figé. SurfaceFlinger envoyait au composer 2.4 une commande inconnue (`0x8000000`), et celui-ci rejetait l'image entière au lieu de cette seule commande. À chaque image, sans fin.

```asm
; android.hardware.graphics.composer@2.4-service, 0x1760c
- e0 06 00 36    tbz  w0, #0, <failed to parse command>
+ 1f 20 03 d5    nop
```

Un saut conditionnel en moins : la commande inconnue est sautée et le reste de l'image s'affiche.

## 6. Des domaines SELinux dont le vendor ignore tout

Android 17 sépare les applis système selon leur SDK cible, d'où `platform_app_36` et `priv_app_36`. Les règles vendor de LineageOS n'en ont jamais entendu parler. L'accueil s'est donc vu refuser `/dev/ion`, n'a pas pu réserver de mémoire graphique, et est mort sur `EGL_NOT_INITIALIZED`.

```lisp
(typepermissive platform_app_36)
(typepermissive priv_app_36)
```

C'est un raccourci, pas une vraie correction : 598 domaines sont permissifs aujourd'hui. Écrire les vraies règles est le gros du travail restant, et la raison de ne rien confier de sensible à cette version.

## 7. Modifier une appli de 150 Mo sans changer sa taille

Sur la 3.1, l'appareil photo a été corrigé sur place, dans une partition déjà présente sur le téléphone. Le fichier doit donc garder sa longueur exacte. La recette :

1. Modifier le bytecode dans le `.dex`, puis recalculer son SHA-1 et son Adler-32.
2. Le recompresser plus fort que l'original pour qu'il tienne au même endroit, et combler avec des zéros.
3. Mettre à jour le CRC et les tailles dans les deux en-têtes ZIP.
4. N'écrire que les blocs modifiés, environ 7 Mo au lieu de 3,8 Go.

La signature de l'APK ne correspond plus au contenu. Android l'accepte pour une appli placée dans une partition système, jamais pour une appli qu'on installe soi-même.

## 8. Fabriquer des partitions Android sans root ni montage

Ni périphérique loop, ni root, ni machine Linux avec le bon noyau. [`outils/e2tar3.py`](../outils/e2tar3.py) lit directement l'image ext4, à un décalage dans `super.img`, et produit un flux tar PAX avec propriétaires, droits et étiquettes SELinux. Les fichiers corrigés sont remplacés au passage, et `mkfs.erofs` lit le flux.

```bash
python3 -I e2tar3.py super.img <offset> system/bin/vold=vold.fixed \
  | mkfs.erofs -zlz4hc,9 -C65536 --mount-point=/ --tar=f system.img
```

## 9. Agrandir une partition sans réécrire les autres

Ajouter les applis Xiaomi obligeait à agrandir `system_ext`. Refaire la table des partitions dynamiques déplace normalement tout : 5,6 Go à réécrire.

Or l'allocateur est déterministe : les mêmes opérations dans le même ordre donnent la même disposition. Le script rejoue donc la liste d'origine, puis ajoute une dernière ligne.

```text
remove_all_groups
add_group qti_dynamic_partitions 6438256640
...
resize system     855486464
resize system_ext 806395904
resize vendor     561152000
resize odm        1667072
resize mi_ext     3596288
resize product    3138686976
resize system_ext 1074311168
```

Les blocs existants ne bougent pas, et l'espace en plus est pris après `product`. Le script compare ensuite les SHA-256 sur le téléphone et ne réécrit que ce qui diffère, ce qui couvre aussi le cas où ce raisonnement serait faux.

## 10. Ce qui reste ouvert

- **SELinux :** remplacer les domaines permissifs par de vraies règles.
- **NFC :** le service s'arrête quand une écriture tombe sur la puce en veille, puis redémarre.
- **Réseau mobile :** l'opérateur refuse l'enregistrement (cause 8) sur la 3.1 comme sur la 4, ce qui oriente vers la SIM ou la ligne. Appels et 5G restent non vérifiés.
- **Écran :** la table de luminosité est linéaire, avec un maximum estimé à 430 nits. Une vraie mesure serait préférable.
- **À propos :** affiche Snapdragon 860, hérité du POCO X3 Pro. La puce est un 855.

[← Retour au projet](../README.fr.md)
