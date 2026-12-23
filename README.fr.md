<p align="center"><img src="docs/images/banner.webp" alt="HyperOS 3.1 sur Xiaomi Mi MIX 3 5G, d'Android 9 à Android 16, avec deux vraies captures : écran d'accueil et À propos du téléphone" width="100%"></p>

<div align="center">

[English](README.md) · **Français** · [Español](README.es.md)

</div>

# HyperOS 3.1 (Android 16) sur Xiaomi Mi MIX 3 5G

![Android 16](https://img.shields.io/badge/Android-16-3DDC84?logo=android&logoColor=white) ![HyperOS 3.1](https://img.shields.io/badge/HyperOS-3.1-FF6900) ![andromeda](https://img.shields.io/badge/device-andromeda-5F8FF0) [![MIT](https://img.shields.io/badge/license-MIT-lightgrey)](LICENSE)

Un téléphone de 2019 livré sous Android 9, qui tourne maintenant sous HyperOS 3.1, slider compris. Ce dépôt contient les outils, les correctifs et le journal complet de ce qui a cassé, et pourquoi.

Par [William M.](https://www.linkedin.com/in/william-moulin), avec l'aide de Claude (Anthropic).

> [!WARNING]
> **Vous pouvez rendre votre téléphone inutilisable.** Uniquement pour `andromeda` (Mi MIX 3 **5G**), jamais pour le modèle 4G (`perseus`). Sauvegardez d'abord EFS, persist, boot et la table des partitions. Aucune garantie.

> [!NOTE]
> **Aucune ROM n'est distribuée ici.** HyperOS appartient à Xiaomi. Vous trouverez la méthode, pas une image prête à flasher.

| Accueil | À propos | Paramètres | Appareil photo |
|:---:|:---:|:---:|:---:|
| <img src="docs/images/home.webp" alt="Écran d'accueil HyperOS 3.1 sur le Mi MIX 3 5G, avec horloge, widget météo et applis" width="200"> | <img src="docs/images/about.webp" alt="Écran À propos du téléphone : Mi MIX 3 5G, HyperOS 3.0.302.0, Android 16, Build by William M." width="200"> | <img src="docs/images/settings.webp" alt="Paramètres d'HyperOS 3.1 en mode sombre, avec Wi-Fi et Bluetooth activés" width="200"> | <img src="docs/images/camera.webp" alt="Appli photo Xiaomi : aperçu d'une montre avec la caméra arrière" width="200"> |

## Ce qui marche

| Fonction | État |
|---|---|
| Démarrage, Wi-Fi, Bluetooth, SIM, son, vibration, recharge | ✅ |
| Caméras arrière et avant | ✅ |
| Slider : l'ouvrir lance la caméra avant, le fermer quitte | ✅ |
| Lecteur d'empreintes | ✅ |
| 5G, GPS, NFC, autonomie | ⏳ pas encore testés au quotidien |
| Mises à jour système (OTA) | ⛔ ne jamais les installer |

Testé sur un seul téléphone, en décembre 2026.

**Sécurité.** Ce n'est pas un système durci : de nombreux domaines SELinux sont encore permissifs et le bootloader est déverrouillé. Évitez pour l'instant les applis bancaires et votre compte principal.

## Le principe

```mermaid
flowchart LR
  A["Portage HyperOS 3.1<br/>pour POCO X3 Pro"] -->|"système, product"| D["HyperOS 3.1<br/>sur Mi MIX 3 5G"]
  B["LineageOS 23<br/>pour Mi MIX 3 5G"] -->|"noyau, pilotes"| D
  C["Correctifs<br/>de ce dépôt"] --> D
```

## Journal des pannes

La partie la plus utile si vous portez HyperOS sur un autre appareil.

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
- [`appli/`](appli/) : Petite appli de signature.

Ce sont les vrais outils du projet, pas un installeur. À lire avant de lancer.

## Contribuer

Ce projet vous a aidé à porter un autre téléphone, ou vous avez trouvé une erreur ? Ouvrez une issue avec votre modèle et un journal, après avoir retiré l'IMEI et le numéro de série. Merci de ne pas demander la ROM.

## Crédits

- **@dykssvayuuser** (dykss4ever) : portage HyperOS 3.1 pour POCO X3 Pro. Rien de tout ceci n'existerait sans lui.
- **Inkypen** : noyau et LineageOS pour `andromeda`.
- **LineageOS**, **TWRP**, **erofs-utils**, **androguard**.

Projet indépendant, sans lien avec Xiaomi. Code sous licence MIT, sauf `vendor/fstab.vendor`, dérivé de LineageOS.
