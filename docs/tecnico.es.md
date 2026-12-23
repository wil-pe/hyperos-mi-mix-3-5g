<div align="center">

[English](technical.md) · [Français](technique.md) · **Español**

</div>

# Bajo el capó

[← Volver al proyecto](../README.es.md)

Cómo un teléfono de 2019 con kernel 4.14 acaba funcionando con Android 17. Todo lo que sigue se observó en un solo teléfono, un Mi MIX 3 5G (`andromeda`, Snapdragon 855). Los desplazamientos solo valen para las versiones citadas.

## 1. Qué viene de dónde

| Partición | Origen | Formato | Tamaño |
|---|---|---|---:|
| `system` | Port de HyperOS 4, `vold` corregido | erofs | 816 MiB |
| `system_ext` | Port de HyperOS 4, más las apps de Xiaomi de la 3.1 | erofs | 1.025 MiB |
| `product` | Port de HyperOS 4, intacto | ext4 | 2.993 MiB |
| `vendor` | LineageOS 23, corregido | erofs | 535 MiB |
| `odm` | LineageOS 23 | | 1,6 MiB |
| `mi_ext` | Port de HyperOS 4, con el perfil del dispositivo | ext4 | 3,4 MiB |
| `boot` | Kernel compilado para este proyecto | | 21 MiB |

La regla que lo mantiene todo unido: la mitad superior (framework, apps) viene de HyperOS, y todo lo que habla con el hardware viene de LineageOS. La mayoría de los fallos están en esa frontera.

## 2. Un kernel que miente, pero no a todos

Android 17 lee `uname` y deduce lo que el kernel sabe hacer. Este dice 4.14, pero su código eBPF (verificador, ring buffer, BTF) fue llevado al nivel del 5.10 por su mantenedor. La capacidad está. Solo el número es incorrecto.

Mentir a todos no funciona: algunos servicios nativos dependen del valor base. La respuesta depende entonces de quién pregunta.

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

¿Ganas de subir más? 5.15 es una trampa. El cargador elige entonces `bind4_inet4_bind_5_15_t`, y este verificador lo rechaza.

Parche completo: [`hyperos4/noyau.patch`](../hyperos4/noyau.patch).

## 3. Unas reglas que bloquean el kernel

Las reglas SELinux de Android 17 incluyen permisos extendidos para mensajes netlink (`nlmsg`). En 4.14, `services_compute_xperms_decision()` solo conoce los ioctl, y su último `else` es un `BUG()`. Una regla venida del futuro basta para detener la máquina.

El parche ignora las reglas de un tipo desconocido. Una comprobación de ioctl nunca las necesita.

## 4. Una instrucción para conservar los datos

El primer arranque de HyperOS 4 terminó en recovery con `enablefilecrypto_failed` y la propuesta de borrarlo todo.

`/data` está cifrado con claves envueltas por el hardware. Para crear una, `vold` pide a la zona segura una clave con una etiqueta. HyperOS 4 envía la etiqueta estándar de Android, `STORAGE_KEY`. La zona segura de este teléfono es de 2019 y solo conoce la de Qualcomm, `FBE_ICE`. Ambas son booleanas: basta con cambiar el número.

```asm
; system/bin/vold, HyperOS 4.0.0.5.XOBCNXM, 0x51ca8
- 49 5a 80 52    mov  w9, #0x2d2     ; Tag::STORAGE_KEY  0x700002d2
+ 29 e9 87 52    mov  w9, #0x3f49    ; Tag::FBE_ICE      0x70003f49
```

El paso de la 3.1 a la 4 se hizo entonces como una actualización, con apps y ajustes incluidos. También hacía falta que los dos ports compartieran las mismas claves de firma y los mismos ajustes de cifrado. No lo des por hecho con otras ROM, y copia antes la partición `metadata`.

Herramienta: [`outils/vold_fbe.py`](../outils/vold_fbe.py).

## 5. El logo congelado

En HyperOS 3.1 el sistema funcionaba detrás de un logo congelado. SurfaceFlinger enviaba al composer 2.4 un comando desconocido (`0x8000000`), y este rechazaba la imagen entera en lugar de ese único comando. En cada imagen, sin fin.

```asm
; android.hardware.graphics.composer@2.4-service, 0x1760c
- e0 06 00 36    tbz  w0, #0, <failed to parse command>
+ 1f 20 03 d5    nop
```

Un salto condicional menos: el comando desconocido se omite y el resto de la imagen se dibuja.

## 6. Dominios SELinux que el vendor no conoce

Android 17 separa las apps del sistema según su SDK de destino, de ahí `platform_app_36` y `priv_app_36`. Las reglas vendor de LineageOS nunca han oído hablar de ellos. A la pantalla de inicio se le negó `/dev/ion`, no pudo reservar memoria gráfica y murió con `EGL_NOT_INITIALIZED`.

```lisp
(typepermissive platform_app_36)
(typepermissive priv_app_36)
```

Es un atajo, no una solución limpia: hoy hay 598 dominios permisivos. Escribir las reglas de verdad es el principal trabajo pendiente, y la razón para no confiar nada sensible a esta versión.

## 7. Editar una app de 150 MB sin cambiar su tamaño

En la 3.1, la cámara se corrigió en el sitio, dentro de una partición ya presente en el teléfono. El archivo debe conservar entonces su longitud exacta. La receta:

1. Cambiar el bytecode en el `.dex` y recalcular su SHA-1 y su Adler-32.
2. Comprimirlo más que el original para que quepa en el mismo hueco, y rellenar con ceros.
3. Actualizar el CRC y los tamaños en las dos cabeceras ZIP.
4. Escribir solo los bloques modificados, unos 7 MB en lugar de 3,8 GB.

La firma del APK ya no coincide con el contenido. Android lo acepta para una app situada en una partición del sistema, nunca para una app que instalas tú.

## 8. Crear particiones Android sin root ni montaje

Sin dispositivo loop, sin root y sin una máquina Linux con el kernel adecuado. [`outils/e2tar3.py`](../outils/e2tar3.py) lee directamente la imagen ext4, en un desplazamiento dentro de `super.img`, y genera un flujo tar PAX con propietarios, permisos y etiquetas SELinux. Los archivos corregidos se sustituyen por el camino, y `mkfs.erofs` lee el flujo.

```bash
python3 -I e2tar3.py super.img <offset> system/bin/vold=vold.fixed \
  | mkfs.erofs -zlz4hc,9 -C65536 --mount-point=/ --tar=f system.img
```

## 9. Ampliar una partición sin reescribir las demás

Añadir las apps de Xiaomi obligaba a ampliar `system_ext`. Rehacer la tabla de particiones dinámicas normalmente lo mueve todo: 5,6 GB por reescribir.

Pero el asignador es determinista: las mismas operaciones en el mismo orden dan la misma disposición. El script repite la lista original y añade una última línea.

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

Los bloques existentes no se mueven y el espacio extra se toma después de `product`. El script compara luego los SHA-256 en el teléfono y solo reescribe lo que difiere, lo que también cubre el caso de que este razonamiento sea erróneo.

## 10. Lo que queda abierto

- **SELinux:** sustituir los dominios permisivos por reglas de verdad.
- **NFC:** el servicio se detiene cuando una escritura encuentra el chip en reposo, y luego se reinicia.
- **Red móvil:** el operador rechaza el registro (causa 8) tanto en la 3.1 como en la 4, lo que apunta a la SIM o a la línea. Llamadas y 5G siguen sin verificar.
- **Pantalla:** la tabla de brillo es lineal, con un máximo estimado de 430 nits. Sería mejor una medición real.
- **Acerca del teléfono:** muestra Snapdragon 860, heredado del POCO X3 Pro. El chip es un 855.

[← Volver al proyecto](../README.es.md)
