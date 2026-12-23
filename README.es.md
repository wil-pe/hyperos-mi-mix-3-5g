<p align="center"><img src="docs/images/banner.webp" alt="HyperOS 3.1 en el Xiaomi Mi MIX 3 5G, de Android 9 a Android 16, con dos capturas reales: pantalla de inicio y Acerca del teléfono" width="100%"></p>

<div align="center">

[English](README.md) · [Français](README.fr.md) · **Español**

</div>

# HyperOS 3.1 (Android 16) en el Xiaomi Mi MIX 3 5G

![Android 16](https://img.shields.io/badge/Android-16-3DDC84?logo=android&logoColor=white) ![HyperOS 3.1](https://img.shields.io/badge/HyperOS-3.1-FF6900) ![andromeda](https://img.shields.io/badge/device-andromeda-5F8FF0) [![MIT](https://img.shields.io/badge/license-MIT-lightgrey)](LICENSE)

Un teléfono de 2019 que salió con Android 9 y que ahora funciona con HyperOS 3.1, slider incluido. Este repositorio contiene las herramientas, los parches y el registro completo de lo que falló y por qué.

Por [William M.](https://www.linkedin.com/in/william-moulin), con la ayuda de Claude (Anthropic).

> [!WARNING]
> **Puedes dejar tu teléfono inservible.** Solo para `andromeda` (Mi MIX 3 **5G**), nunca para el modelo 4G (`perseus`). Haz antes una copia de EFS, persist, boot y la tabla de particiones. Sin garantía.

> [!NOTE]
> **Aquí no se distribuye ninguna ROM.** HyperOS pertenece a Xiaomi. Encontrarás el método, no una imagen lista para flashear.

| Inicio | Acerca del teléfono | Ajustes | Cámara |
|:---:|:---:|:---:|:---:|
| <img src="docs/images/home.webp" alt="Pantalla de inicio de HyperOS 3.1 en el Mi MIX 3 5G, con reloj, widget del tiempo y apps" width="200"> | <img src="docs/images/about.webp" alt="Pantalla Acerca del teléfono: Mi MIX 3 5G, HyperOS 3.0.302.0, Android 16, Build by William M." width="200"> | <img src="docs/images/settings.webp" alt="Ajustes de HyperOS 3.1 en modo oscuro, en francés, con Wi-Fi y Bluetooth activados" width="200"> | <img src="docs/images/camera.webp" alt="App de cámara de Xiaomi mostrando un reloj con la cámara trasera" width="200"> |

## Qué funciona

| Función | Estado |
|---|---|
| Arranque, Wi-Fi, Bluetooth, SIM, sonido, vibración, carga | ✅ |
| Cámaras trasera y frontal | ✅ |
| Slider: al abrirlo se inicia la cámara frontal, al cerrarlo se sale | ✅ |
| Lector de huellas | ✅ |
| 5G, GPS, NFC, batería | ⏳ aún sin probar en el uso diario |
| Actualizaciones del sistema (OTA) | ⛔ no instalarlas nunca |

Probado en un solo teléfono, en diciembre de 2026.

**Seguridad.** No es un sistema reforzado: muchos dominios SELinux siguen en modo permisivo y el bootloader está desbloqueado. Por ahora, evita las apps bancarias y tu cuenta principal.

## Cómo encaja todo

```mermaid
flowchart LR
  A["Port de HyperOS 3.1<br/>para POCO X3 Pro"] -->|"sistema, product"| D["HyperOS 3.1<br/>en Mi MIX 3 5G"]
  B["LineageOS 23<br/>para Mi MIX 3 5G"] -->|"kernel, drivers"| D
  C["Parches<br/>de este repositorio"] --> D
```

## Registro de fallos

La parte más útil si estás portando HyperOS a otro dispositivo.

| Síntoma | Causa | Solución |
|---|---|---|
| Reinicio en bucle cada 3 s | Prefijos duplicados (`ro.cust.test`, `ro.miui.`) en `vendor_property_contexts` | Eliminados en vendor |
| Los componentes de red BPF exigen un kernel 5.4 | El kernel es un 4.14 | El kernel declara 5.4.186: `outils/mkboot.py` |
| Logo infinito, reinicios del watchdog | `sys.haptic.motor=zlinear` hace esperar un servicio de vibración ausente | Propiedad eliminada |
| `system_server` sin memoria | `dalvik.vm.heapsize=36m` en el sistema HyperOS | 512m en vendor |
| Todo funciona, pero la pantalla sigue en el logo | Comando desconocido `0x8000000`: el composer 2.4 descarta la imagen entera | Una instrucción cambiada por `nop`: `outils/composer_patch.py` |
| Sin teclado | Restos de LineageOS en `/data`: Format Data había fallado sin avisar | Borrado verificado: `scripts/19-formater.sh` |
| El NFC falla cada segundo | `libnfc-nci.conf` estaba en el sistema LineageOS | Copiado a `/vendor/etc` |
| Sin menú de huella | `android.hardware.fingerprint.xml` estaba en el sistema LineageOS | Copiado a `/vendor/etc/permissions` |
| La cámara se cierra | La app está fijada al perfil `marble` y llama a un servicio ausente | Perfil genérico: `outils/camera_1_profil.py` |
| Cámara frontal: «no se puede conectar» | Falta la etiqueta `com.xiaomi.cameraid.role.cameraId`: la app abre la cámara `-1` | Cámara 1 por defecto: `outils/camera_2_avant.py` |
| Slider ignorado | HyperOS 3 ya no lo gestiona | `vendor/hos_slider.sh` escucha las teclas `0x253` (abierto) y `0x252` (cerrado) |
| CPU ocupada sin motivo | `sensors.touch.so` consulta un archivo que el kernel no tiene | Eliminado de `vendor/hals.conf`: cerca de un 30 % menos de CPU en reposo (una medición antes y otra después) |

> [!TIP]
> **La lección principal:** al reemplazar el sistema de una ROM también se pierden los ajustes de hardware que guardaba allí. Comparar `getprop` y `etc/permissions` antes y después ahorra horas.

## Contenido

- [`scripts/`](scripts/): Scripts de macOS (adb, fastboot) para respaldar, instalar y diagnosticar. Esperan imágenes que debes construir tú mismo.
- [`outils/`](outils/): conversión de ext4 a tar con atributos, kernel, búsqueda en dex, parches. Los offsets dependen de la versión y las aserciones detienen el script si un archivo es distinto.
- [`vendor/`](vendor/): Archivos y propiedades añadidos a la partición vendor.
- [`appli/`](appli/): Pequeña app de firma.

Son las herramientas reales del proyecto, no un instalador. Los mensajes de los scripts están en francés. Léelos antes de ejecutarlos.

## Contribuir

¿Te ayudó a portar otro teléfono o encontraste un error? Abre una issue con tu modelo y un registro, sin IMEI ni número de serie. Por favor, no pidas la ROM.

## Créditos

- **@dykssvayuuser** (dykss4ever): port de HyperOS 3.1 para el POCO X3 Pro. Nada de esto existiría sin él.
- **Inkypen**: kernel y LineageOS para `andromeda`.
- **LineageOS**, **TWRP**, **erofs-utils**, **androguard**.

Proyecto independiente, sin relación con Xiaomi. Código bajo licencia MIT, salvo `vendor/fstab.vendor`, derivado de LineageOS.
