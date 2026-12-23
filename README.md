# HyperOS 3.1 (Android 16) sur Xiaomi Mi MIX 3 5G

Faire tourner HyperOS 3.1 sur un téléphone de 2019 (`andromeda`, Snapdragon 855) livré sous Android 9 : outils, correctifs et journal des pannes, par [William M.](https://www.linkedin.com/in/william-moulin), avec l'aide de Claude (Anthropic).

*English: tools, patches and a debugging log for running HyperOS 3.1 (Android 16) on the Xiaomi Mi MIX 3 5G. No ROM image is distributed here.*

> **Ce dépôt ne contient pas de ROM.** HyperOS appartient à Xiaomi. Vous y trouverez la méthode, pas une image prête à flasher.

> **Risque réel de rendre le téléphone inutilisable.** Sauvegardez d'abord EFS, persist, boot et la table des partitions. Uniquement pour `andromeda`, jamais pour le Mi MIX 3 4G (`perseus`). Aucune garantie.

## État (décembre 2026, testé sur un seul téléphone)

| Fonction | État |
|---|---|
| Démarrage, Wi-Fi, Bluetooth, SIM, son, vibration, recharge | OK |
| Caméras arrière et avant | OK |
| Slider : l'ouvrir lance la caméra avant, le fermer quitte | OK |
| Lecteur d'empreintes | OK |
| 5G, GPS, NFC, autonomie | pas encore testés à l'usage |
| Mises à jour système (OTA) | à ne jamais installer |

**Sécurité : ce n'est pas un système durci.** Pour la mise au point, de nombreux domaines SELinux sont en mode permissif et le bootloader est déverrouillé. À éviter pour la banque ou un compte principal.

## Le principe

Trois pièces assemblées dans les partitions dynamiques :

1. **Le système** (`system`, `system_ext`, `product`, `mi_ext`, `odm`) vient d'un portage HyperOS 3.1 pour POCO X3 Pro (`vayu`), même famille de processeur.
2. **Le matériel** (`vendor`, noyau) vient de LineageOS 23 pour `andromeda`.
3. **Les correctifs** de ce dépôt font parler les deux.

## Journal des pannes

La partie la plus utile si vous portez HyperOS sur un autre appareil.

| Symptôme | Cause | Correction |
|---|---|---|
| Boucle de 3 s | Préfixes en double (`ro.cust.test`, `ro.miui.`) dans `vendor_property_contexts` | Retirés côté vendor |
| Composants réseau (BPF) exigeant un noyau 5.4 | Le noyau est un 4.14 | Le noyau annonce 5.4.186 (`outils/mkboot.py`) |
| Logo sans fin, chien de garde | `sys.haptic.motor=zlinear` fait attendre le service `IVibrator/vibratorfeature`, absent | Propriété retirée |
| `system_server` à court de mémoire | `dalvik.vm.heapsize=36m` dans le système HyperOS | 512m côté vendor |
| Tout tourne, mais l'écran reste figé sur le logo | Commande inconnue `0x8000000` : le composer 2.4 rejette l'image entière | Une instruction remplacée par `nop` (`outils/composer_patch.py`) |
| Pas de clavier | Restes de LineageOS dans `/data` : le Format Data avait échoué sans bruit | Effacement vérifié (`scripts/19-formater.sh`) |
| NFC qui plante chaque seconde | `libnfc-nci.conf` était dans le système LineageOS | Copié dans `/vendor/etc` |
| Pas de menu empreinte | `android.hardware.fingerprint.xml` était dans le système LineageOS | Copié dans `/vendor/etc/permissions` |
| La caméra plante | L'appli photo est figée sur le profil `marble` et appelle un service absent | Profil générique (`outils/camera_1_profil.py`) |
| Caméra avant : « impossible de se connecter » | L'étiquette `com.xiaomi.cameraid.role.cameraId` n'existe pas : l'appli ouvre la caméra `-1` | Caméra 1 par défaut (`outils/camera_2_avant.py`) |
| Slider ignoré | HyperOS 3 ne gère plus le slider | `vendor/hos_slider.sh` écoute les touches `0x253` (ouvert) et `0x252` (fermé) |

**La leçon générale :** en remplaçant le système d'une ROM, on perd aussi les réglages matériels qu'elle y rangeait. Comparer les `getprop` et les `etc/permissions` avant et après fait gagner des heures.

## Contenu

- `scripts/` : scripts macOS (adb et fastboot) utilisés pour sauvegarder, installer et diagnostiquer. Ils attendent des images que vous devez construire vous-même.
- `outils/` : conversion ext4 vers tar avec les attributs, noyau, recherche dans les dex, correctifs. Les décalages sont propres aux versions utilisées ; des assertions arrêtent le script si le fichier diffère.
- `vendor/` : fichiers et propriétés ajoutés à la partition vendor.
- `appli/` : petite appli de signature.

Ce sont les outils réels du projet, pas un installeur : chemins à adapter, lecture conseillée avant toute exécution.

## Crédits

- **@dykssvayuuser** (dykss4ever) : portage HyperOS 3.1 pour POCO X3 Pro, sans lequel rien de ceci n'existerait
- **Inkypen** : noyau et LineageOS pour `andromeda`
- **LineageOS**, **TWRP**, **erofs-utils**, **androguard**

Projet indépendant, sans lien avec Xiaomi. Code de ce dépôt sous licence MIT, sauf `vendor/fstab.vendor`, dérivé de LineageOS.
