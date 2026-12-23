<p align="center"><img src="docs/images/banner.webp" alt="HyperOS 4 sur Xiaomi Mi MIX 3 5G, d'Android 9 à Android 17, avec deux vraies captures : écran d'accueil et À propos du téléphone" width="100%"></p>

<div align="center">

[English](README.md) · **Français** · [Español](README.es.md)

</div>

# HyperOS 4 (Android 17) sur Xiaomi Mi MIX 3 5G

![Android 17](https://img.shields.io/badge/Android-17-3DDC84?logo=android&logoColor=white) ![HyperOS 4](https://img.shields.io/badge/HyperOS-4-FF6900) ![andromeda](https://img.shields.io/badge/device-andromeda-5F8FF0) [![MIT](https://img.shields.io/badge/license-MIT-lightgrey)](LICENSE)

Un téléphone de 2019 livré sous Android 9, qui tourne maintenant sous HyperOS 4, slider compris. Il est passé par HyperOS 3.1, puis à la 4 comme une mise à jour, sans effacer ses données. Ce dépôt contient les outils, les correctifs et le journal complet de ce qui a cassé, et pourquoi.

Par [William M.](https://www.linkedin.com/in/william-moulin), avec l'aide de Claude (Anthropic).

> [!WARNING]
> **Vous pouvez rendre votre téléphone inutilisable.** Uniquement pour `andromeda` (Mi MIX 3 **5G**), jamais pour le modèle 4G (`perseus`). Sauvegardez d'abord EFS, persist, boot et la table des partitions. Aucune garantie.

> [!NOTE]
> **Aucune ROM n'est distribuée ici.** HyperOS appartient à Xiaomi. Vous trouverez la méthode, pas une image prête à flasher.

| Accueil | À propos | Paramètres | Appareil photo |
|:---:|:---:|:---:|:---:|
| <img src="docs/images/home.webp" alt="Écran d'accueil HyperOS 4 sur le Mi MIX 3 5G, avec horloge, widget météo et applis" width="200"> | <img src="docs/images/about.webp" alt="Écran À propos du téléphone : Mi MIX 3 5G, HyperOS 4.0.0.5, Build by William M." width="200"> | <img src="docs/images/settings.webp" alt="Paramètres d'HyperOS 4, avec Wi-Fi et Bluetooth activés" width="200"> | <img src="docs/images/camera.webp" alt="Appli photo Xiaomi : aperçu d'une montre avec la caméra arrière" width="200"> |

## Ce qui marche

| Fonction | État |
|---|---|
| Démarrage, Wi-Fi, Bluetooth, son, vibration, recharge | ✅ |
| Caméras arrière et avant | ✅ |
| Slider : l'ouvrir lance la caméra avant, le fermer quitte | ✅ |
| Lecteur d'empreintes | ✅ |
| GPS | ✅ |
| Applis Xiaomi : appareil photo, Galerie, Horloge, Vidéo | ✅ |
| Google Play | ✅ |
| NFC | ⚠️ le service plante parfois, puis redémarre seul |
| Appels, données mobiles, 5G | ⏳ non vérifiés : la SIM est lue et les réseaux sont trouvés, mais l'opérateur refuse cette SIM (cause 8) |
| Autonomie | ⏳ pas encore mesurée |
| Mises à jour système (OTA) | ⛔ ne jamais les installer |

Testé sur un seul téléphone, en décembre 2026.

**Sécurité.** Ce n'est pas un système durci : presque tous les domaines SELinux sont encore permissifs (voir [`selinux-ajouts.cil`](hyperos4/selinux-ajouts.cil)) et le bootloader est déverrouillé. Évitez pour l'instant les applis bancaires et votre compte principal.

## Le principe

```mermaid
flowchart LR
  A["Portage HyperOS 4 (bêta)<br/>pour POCO X3 Pro"] -->|"système, product"| D["HyperOS 4<br/>sur Mi MIX 3 5G"]
  E["Portage HyperOS 3.1"] -->|"photo, galerie, horloge, vidéo"| D
  B["LineageOS 23<br/>pour Mi MIX 3 5G"] -->|"pilotes, noyau corrigé"| D
  C["Correctifs<br/>de ce dépôt"] --> D
```

## Sous le capot

Quelques-unes des astuces qui ont rendu ça possible, détaillées dans **[la page technique](docs/technique.md)** :

- Un noyau 4.14 qui annonce 5.10, mais seulement aux processus qui ont besoin de l'entendre.
- Une seule instruction ARM changée dans `vold`, et les données chiffrées survivent au saut vers Android 17.
- Une appli de 150 Mo modifiée sur place, sans changer sa taille d'un octet.
- Des partitions Android fabriquées sans root et sans rien monter.

## Journal des pannes

La partie la plus utile si vous portez HyperOS sur un autre appareil.

### HyperOS 4

| Symptôme | Cause | Correction |
|---|---|---|
| Blocage dès le chargement des règles SELinux d'Android 17 | Elles contiennent des règles netlink (`nlmsg`), et le noyau 4.14 tombe sur `BUG()` | Ces règles sont ignorées : [`noyau.patch`](hyperos4/noyau.patch) |
| Programmes eBPF refusés | Android 17 regarde le numéro de version du noyau, pas ce qu'il sait faire. Celui-ci contient l'eBPF du 5.10 | Annoncer 5.10 aux chargeurs, à netd et aux applis. Pas 5.15 : `bind4_inet4_bind_5_15_t` est rejeté |
| Retour en recovery, `enablefilecrypto_failed` | `vold` demande les clés de stockage avec une étiquette inconnue de la zone sécurisée de 2019 | Une instruction : `outils/vold_fbe.py`. C'est ce qui a permis la mise à jour sans effacement |
| L'écran d'accueil plante en boucle, `EGL_NOT_INITIALIZED` | Les nouveaux domaines SELinux `platform_app_36` et `priv_app_36` sont absents des anciennes règles vendor : pas de mémoire graphique | Domaines ajoutés aux règles vendor |
| Environ 7 000 erreurs en 2 minutes : `requesting nits when no mapping exists` | Pas de table de luminosité pour cet écran | Fichier dans `/vendor/etc/displayconfig`, nommé d'après l'identifiant de l'écran |
| `iorapd`, `traced` et `millet_monitor` redémarrent sans fin | Services qui échouent sur cette version | Désactivés. Processeur au repos : 13 % sur la 3.1, 8 % sur la 4 (une mesure chacune) |
| Pas d'appareil photo Xiaomi | Le portage fournit une appli photo ASUS | Appli de la 3.1 ajoutée à `system_ext`, avec ses permissions ; le slider l'ouvre |

### HyperOS 3.1

| Symptôme | Cause | Correction |
|---|---|---|
| Boucle de démarrage de 3 s | Préfixes en double (`ro.cust.test`, `ro.miui.`) dans `vendor_property_contexts` | Retirés côté vendor |
| Les composants réseau BPF exigent un noyau 5.4 | Le noyau est un 4.14 | Le noyau annonce 5.4.186 : `outils/mkboot.py` |
| Logo sans fin, chien de garde | `sys.haptic.motor=zlinear` fait attendre un service de vibration absent | Propriété retirée |
| `system_server` à court de mémoire | `dalvik.vm.heapsize=36m` dans le système HyperOS | 512m côté vendor |
| Tout tourne, mais l'écran reste figé sur le logo | Commande inconnue `0x8000000` : le composer 2.4 rejette l'image entière | Une instruction remplacée par `nop` : `outils/composer_patch.py` |
| Pas de clavier | Restes de LineageOS dans `/data` : le Format Data avait échoué sans bruit | Effacement vérifié : `scripts/19-formater.sh` |
| Le NFC plante chaque seconde | `libnfc-nci.conf` était dans le système LineageOS | Copié dans `/vendor/etc` |
| Pas de menu empreinte | `android.hardware.fingerprint.xml` était dans le système LineageOS | Copié dans `/vendor/etc/permissions` |
| La caméra plante | L'appli est figée sur le profil `marble` et appelle un service absent | Profil générique : `outils/camera_1_profil.py` |
| Caméra avant : « impossible de se connecter » | L'étiquette `com.xiaomi.cameraid.role.cameraId` manque : l'appli ouvre la caméra `-1` | Caméra 1 par défaut : `outils/camera_2_avant.py` |
| Slider ignoré | HyperOS 3 ne le gère plus | `vendor/hos_slider.sh` écoute les touches `0x253` (ouvert) et `0x252` (fermé) |
| Processeur occupé pour rien | `sensors.touch.so` interroge un fichier absent du noyau | Retiré de `vendor/hals.conf` : environ 30 % de processeur en moins au repos (une mesure avant, une après) |

> [!TIP]
> **La leçon principale :** en remplaçant le système d'une ROM, on perd aussi les réglages matériels qu'elle y rangeait. Comparer les `getprop` et les `etc/permissions` avant et après fait gagner des heures.

## Contenu

- [`scripts/`](scripts/) : Scripts macOS (adb, fastboot) pour sauvegarder, installer et diagnostiquer. Ils attendent des images que vous construisez vous-même.
- [`outils/`](outils/) : Conversion ext4 vers tar avec les attributs, noyau, recherche dans les dex, correctifs. Les décalages sont propres aux versions utilisées, et des assertions arrêtent le script si un fichier diffère.
- [`vendor/`](vendor/) : Fichiers et propriétés ajoutés à la partition vendor.
- [`hyperos4/`](hyperos4/) : Correctif du noyau, ajouts SELinux, table de luminosité et slider pour HyperOS 4. Le correctif du noyau suit la licence du noyau Linux (GPL-2.0).
- [`appli/`](appli/) : Petite appli de signature.

Ce sont les vrais outils du projet, pas un installeur. À lire avant de lancer.

## Contribuer

Ce projet vous a aidé à porter un autre téléphone, ou vous avez trouvé une erreur ? Ouvrez une issue avec votre modèle et un journal, après avoir retiré l'IMEI et le numéro de série. Merci de ne pas demander la ROM.

## Crédits

- **@dykssvayuuser** (dykss4ever) : portages HyperOS 3.1 et HyperOS 4 pour POCO X3 Pro. Rien de tout ceci n'existerait sans lui.
- **Inkypen** : noyau et LineageOS pour `andromeda`.
- **LineageOS**, **TWRP**, **erofs-utils**, **androguard**.

Projet indépendant, sans lien avec Xiaomi. Code sous licence MIT, sauf `vendor/fstab.vendor`, dérivé de LineageOS, et `hyperos4/noyau.patch` (GPL-2.0).
