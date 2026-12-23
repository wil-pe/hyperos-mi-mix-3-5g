<p align="center"><img src="docs/images/banner.webp" alt="HyperOS 4 en el Xiaomi Mi MIX 3 5G, de Android 9 a Android 17, con dos capturas reales: pantalla de inicio y Acerca del teléfono" width="100%"></p>

<div align="center">

[English](README.md) · [Français](README.fr.md) · **Español**

</div>

# HyperOS 4 (Android 17) en el Xiaomi Mi MIX 3 5G

![Android 17](https://img.shields.io/badge/Android-17-3DDC84?logo=android&logoColor=white) ![HyperOS 4](https://img.shields.io/badge/HyperOS-4-FF6900) ![andromeda](https://img.shields.io/badge/device-andromeda-5F8FF0) [![MIT](https://img.shields.io/badge/license-MIT-lightgrey)](LICENSE)

Un teléfono de 2019 que salió con Android 9 y que ahora funciona con HyperOS 4, slider incluido. Pasó primero por HyperOS 3.1 y luego a la 4 como una actualización, sin borrar sus datos. Este repositorio contiene las herramientas, los parches y el registro completo de lo que falló y por qué.

Por [William M.](https://www.linkedin.com/in/william-moulin), con la ayuda de Claude (Anthropic).

> [!WARNING]
> **Puedes dejar tu teléfono inservible.** Solo para `andromeda` (Mi MIX 3 **5G**), nunca para el modelo 4G (`perseus`). Haz antes una copia de EFS, persist, boot y la tabla de particiones. Sin garantía.

> [!NOTE]
> **Aquí no se distribuye ninguna ROM.** HyperOS pertenece a Xiaomi. Encontrarás el método, no una imagen lista para flashear.

| Inicio | Acerca del teléfono | Ajustes | Cámara |
|:---:|:---:|:---:|:---:|
| <img src="docs/images/home.webp" alt="Pantalla de inicio de HyperOS 4 en el Mi MIX 3 5G, con reloj, widget del tiempo y apps" width="200"> | <img src="docs/images/about.webp" alt="Pantalla Acerca del teléfono: Mi MIX 3 5G, HyperOS 4.0.0.5, Build by William M." width="200"> | <img src="docs/images/settings.webp" alt="Ajustes de HyperOS 4, en francés, con Wi-Fi y Bluetooth activados" width="200"> | <img src="docs/images/camera.webp" alt="App de cámara de Xiaomi mostrando un reloj con la cámara trasera" width="200"> |

## Qué funciona

| Función | Estado |
|---|---|
| Arranque, Wi-Fi, Bluetooth, sonido, vibración, carga | ✅ |
| Cámaras trasera y frontal | ✅ |
| Slider: al abrirlo se inicia la cámara frontal, al cerrarlo se sale | ✅ |
| Lector de huellas | ✅ |
| GPS | ✅ |
| Apps de Xiaomi: cámara, Galería, Reloj, Video | ✅ |
| Google Play | ✅ |
| NFC | ⚠️ el servicio falla a veces y se reinicia solo |
| Llamadas, datos móviles, 5G | ⏳ sin verificar: la SIM se lee y se encuentran las redes, pero el operador rechaza esta SIM (causa 8) |
| Duración de la batería | ⏳ aún sin medir |
| Actualizaciones del sistema (OTA) | ⛔ no instalarlas nunca |

Probado en un solo teléfono, en diciembre de 2026.

**Seguridad.** No es un sistema reforzado: casi todos los dominios SELinux siguen en modo permisivo (ver [`selinux-ajouts.cil`](hyperos4/selinux-ajouts.cil)) y el bootloader está desbloqueado. Por ahora, evita las apps bancarias y tu cuenta principal.

## Cómo encaja todo

```mermaid
flowchart LR
  A["Port de HyperOS 4 (beta)<br/>para POCO X3 Pro"] -->|"sistema, product"| D["HyperOS 4<br/>en Mi MIX 3 5G"]
  E["Port de HyperOS 3.1"] -->|"cámara, galería, reloj, video"| D
  B["LineageOS 23<br/>para Mi MIX 3 5G"] -->|"drivers, kernel corregido"| D
  C["Parches<br/>de este repositorio"] --> D
```

## Bajo el capó

Algunos de los trucos que lo hicieron posible, detallados en **[la página técnica](docs/tecnico.es.md)**:

- Un kernel 4.14 que anuncia 5.10, pero solo a los procesos que necesitan oírlo.
- Una sola instrucción ARM cambiada en `vold`, y los datos cifrados sobreviven al salto a Android 17.
- Una app de 150 MB editada en el sitio, sin cambiar su tamaño ni un byte.
- Particiones Android creadas sin root y sin montar nada.

## Registro de fallos

La parte más útil si estás portando HyperOS a otro dispositivo.

### HyperOS 4

| Síntoma | Causa | Solución |
|---|---|---|
| Se bloquea al cargar las reglas SELinux de Android 17 | Contienen reglas netlink (`nlmsg`) y el kernel 4.14 llega a un `BUG()` | Esas reglas se ignoran: [`noyau.patch`](hyperos4/noyau.patch) |
| Programas eBPF rechazados | Android 17 mira el número de versión del kernel, no lo que sabe hacer. Este incluye el eBPF del 5.10 | Anunciar 5.10 a los cargadores, a netd y a las apps. No 5.15: `bind4_inet4_bind_5_15_t` es rechazado |
| Vuelve al recovery, `enablefilecrypto_failed` | `vold` pide las claves de almacenamiento con una etiqueta que la zona segura de 2019 no conoce | Una instrucción: `outils/vold_fbe.py`. Es lo que permitió actualizar sin borrar nada |
| La pantalla de inicio falla en bucle, `EGL_NOT_INITIALIZED` | Los nuevos dominios SELinux `platform_app_36` y `priv_app_36` no existen en las reglas vendor antiguas: sin memoria gráfica | Dominios añadidos a las reglas vendor |
| Unos 7.000 errores en 2 minutos: `requesting nits when no mapping exists` | No hay tabla de brillo para esta pantalla | Archivo en `/vendor/etc/displayconfig`, con el identificador de la pantalla en el nombre |
| `iorapd`, `traced` y `millet_monitor` se reinician sin fin | Servicios que fallan en esta versión | Desactivados. Uso del procesador en reposo: 13 % en la 3.1, 8 % en la 4 (una medición cada una) |
| Sin cámara de Xiaomi | El port trae una app de cámara de ASUS | App de la 3.1 añadida a `system_ext`, con sus permisos; el slider la abre |

### HyperOS 3.1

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
- [`hyperos4/`](hyperos4/): Parche del kernel, añadidos SELinux, tabla de brillo y slider para HyperOS 4. El parche del kernel sigue la licencia del kernel Linux (GPL-2.0).
- [`appli/`](appli/): Pequeña app de firma.

Son las herramientas reales del proyecto, no un instalador. Los mensajes de los scripts están en francés. Léelos antes de ejecutarlos.

## Contribuir

¿Te ayudó a portar otro teléfono o encontraste un error? Abre una issue con tu modelo y un registro, sin IMEI ni número de serie. Por favor, no pidas la ROM.

## Créditos

- **@dykssvayuuser** (dykss4ever): ports de HyperOS 3.1 y HyperOS 4 para el POCO X3 Pro. Nada de esto existiría sin él.
- **Inkypen**: kernel y LineageOS para `andromeda`.
- **LineageOS**, **TWRP**, **erofs-utils**, **androguard**.

Proyecto independiente, sin relación con Xiaomi. Código bajo licencia MIT, salvo `vendor/fstab.vendor`, derivado de LineageOS, y `hyperos4/noyau.patch` (GPL-2.0).
