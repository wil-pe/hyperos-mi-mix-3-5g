<p align="center"><img src="docs/images/banner.webp" alt="HyperOS 4 on the Xiaomi Mi MIX 3 5G, from Android 9 to Android 17, with two real screenshots: home screen and About phone" width="100%"></p>

<div align="center">

**English** · [Français](README.fr.md) · [Español](README.es.md)

</div>

# HyperOS 4 (Android 17) on the Xiaomi Mi MIX 3 5G

![Android 17](https://img.shields.io/badge/Android-17-3DDC84?logo=android&logoColor=white) ![HyperOS 4](https://img.shields.io/badge/HyperOS-4-FF6900) ![andromeda](https://img.shields.io/badge/device-andromeda-5F8FF0) [![MIT](https://img.shields.io/badge/license-MIT-lightgrey)](LICENSE)

A 2019 phone that shipped with Android 9, now running HyperOS 4, slider included. It went through HyperOS 3.1 first, then moved to 4 as an update, without wiping its data. This repository holds the tools, the patches and the full log of what broke and why.

By [William M.](https://www.linkedin.com/in/william-moulin), with the help of Claude (Anthropic).

> [!WARNING]
> **This can brick your phone.** For `andromeda` (Mi MIX 3 **5G**) only, never for the 4G model (`perseus`). Back up EFS, persist, boot and the partition table first. No warranty.

> [!NOTE]
> **No ROM is distributed here.** HyperOS belongs to Xiaomi. You get the method, not a ready-to-flash image.

| Home | About phone | Settings | Camera |
|:---:|:---:|:---:|:---:|
| <img src="docs/images/home.webp" alt="HyperOS 4 home screen on the Mi MIX 3 5G, with clock, weather widget and apps" width="200"> | <img src="docs/images/about.webp" alt="About phone screen: Mi MIX 3 5G, HyperOS 4.0.0.5, Build by William M." width="200"> | <img src="docs/images/settings.webp" alt="HyperOS 4 Settings in French, with Wi-Fi and Bluetooth on" width="200"> | <img src="docs/images/camera.webp" alt="Xiaomi camera app previewing a watch with the rear camera" width="200"> |

## What works

| Feature | Status |
|---|---|
| Boot, Wi-Fi, Bluetooth, sound, vibration, charging | ✅ |
| Rear and front cameras | ✅ |
| Slider: open for the front camera, close to leave | ✅ |
| Fingerprint reader | ✅ |
| GPS | ✅ |
| Xiaomi Camera, Gallery, Clock and Video apps | ✅ |
| Google Play | ✅ |
| NFC | ⚠️ the service sometimes crashes, then restarts by itself |
| Calls, mobile data, 5G | ⏳ not verified: the SIM is read and networks are found, but the carrier refuses this SIM (cause 8) |
| Battery life | ⏳ not measured yet |
| System updates (OTA) | ⛔ never install them |

Tested on a single phone, December 2026.

**Security.** This is not a hardened system: nearly all SELinux domains are still permissive (see [`selinux-ajouts.cil`](hyperos4/selinux-ajouts.cil)) and the bootloader is unlocked. Keep banking apps and your main account off it for now.

## How it fits together

```mermaid
flowchart LR
  A["HyperOS 4 port (beta)<br/>for POCO X3 Pro"] -->|"system, product"| D["HyperOS 4<br/>on Mi MIX 3 5G"]
  E["HyperOS 3.1 port"] -->|"camera, gallery, clock, video"| D
  B["LineageOS 23<br/>for Mi MIX 3 5G"] -->|"drivers, patched kernel"| D
  C["Patches<br/>from this repo"] --> D
```

## Under the hood

Some of the things that made this possible, detailed in **[the technical page](docs/technical.md)**:

- A 4.14 kernel that reports 5.10, but only to the processes that need to hear it.
- One ARM instruction changed in `vold`, and the encrypted data survives the jump to Android 17.
- A 150 MB app edited in place, without changing its size by a single byte.
- Android partitions built without root and without mounting anything.

## Debugging log

The most useful part if you are porting HyperOS to another device.

### HyperOS 4

| Symptom | Cause | Fix |
|---|---|---|
| Device freezes as soon as the Android 17 policy loads | The policy carries netlink (`nlmsg`) rules; the 4.14 kernel hits `BUG()` on them | Those rules are ignored: [`noyau.patch`](hyperos4/noyau.patch) |
| eBPF programs refused | Android 17 checks the kernel version number, not what the kernel can do. This one carries the 5.10 eBPF code | Report 5.10 to the loaders, netd and apps. Not 5.15: `bind4_inet4_bind_5_15_t` is rejected |
| Falls into recovery, `enablefilecrypto_failed` | `vold` asks for storage keys with a tag that the 2019 secure world does not know | One instruction: `outils/vold_fbe.py`. This is what made the update possible without a wipe |
| Home screen crash loop, `EGL_NOT_INITIALIZED` | New SELinux domains `platform_app_36` and `priv_app_36` are unknown to the old vendor policy, so no GPU memory | Domains added to the vendor policy |
| About 7,000 errors in 2 minutes: `requesting nits when no mapping exists` | No brightness table for this screen | File in `/vendor/etc/displayconfig`, named after the display ID |
| `iorapd`, `traced` and `millet_monitor` restart forever | Services that fail on this build | Disabled. Idle CPU use: 13% on 3.1, 8% on 4 (one measurement each) |
| No Xiaomi camera | The port ships an ASUS camera app | 3.1 app added to `system_ext`, with its permissions; the slider opens it |

### HyperOS 3.1

| Symptom | Cause | Fix |
|---|---|---|
| 3-second boot loop | Duplicate prefixes (`ro.cust.test`, `ro.miui.`) in `vendor_property_contexts` | Removed on the vendor side |
| BPF network components require kernel 5.4 | The kernel is a 4.14 | Kernel reports 5.4.186: `outils/mkboot.py` |
| Endless logo, watchdog restarts | `sys.haptic.motor=zlinear` makes the system wait for a missing vibrator service | Property removed |
| `system_server` out of memory | `dalvik.vm.heapsize=36m` in the HyperOS system | 512m on the vendor side |
| Everything runs, but the screen stays on the logo | Unknown command `0x8000000`: the 2.4 composer drops the whole frame | One instruction replaced by `nop`: `outils/composer_patch.py` |
| No keyboard | LineageOS leftovers in `/data`: Format Data had failed silently | Verified wipe: `scripts/19-formater.sh` |
| NFC crashes every second | `libnfc-nci.conf` lived in the LineageOS system | Copied to `/vendor/etc` |
| No fingerprint menu | `android.hardware.fingerprint.xml` lived in the LineageOS system | Copied to `/vendor/etc/permissions` |
| Camera crashes | The app is locked to the `marble` profile and calls a missing service | Generic profile: `outils/camera_1_profil.py` |
| Front camera: "can't connect" | Tag `com.xiaomi.cameraid.role.cameraId` is missing, so the app opens camera `-1` | Defaults to camera 1: `outils/camera_2_avant.py` |
| Slider ignored | HyperOS 3 no longer handles it | `vendor/hos_slider.sh` listens for keys `0x253` (open) and `0x252` (closed) |
| CPU busy for nothing | `sensors.touch.so` polls a file this kernel does not have | Removed from `vendor/hals.conf`: idle CPU use down about 30% (one measurement before, one after) |

> [!TIP]
> **Main lesson:** when you replace a ROM's system partition, you also lose the hardware settings stored in it. Comparing `getprop` and `etc/permissions` before and after saves hours.

## What's inside

- [`scripts/`](scripts/): macOS scripts (adb, fastboot) to back up, install and diagnose. They expect images you build yourself.
- [`outils/`](outils/): ext4 to tar conversion with attributes, kernel, dex search, patches. Offsets are version-specific, and assertions stop the script if a file differs.
- [`vendor/`](vendor/): Files and properties added to the vendor partition.
- [`hyperos4/`](hyperos4/): Kernel patch, SELinux additions, brightness table and slider for HyperOS 4. The kernel patch follows the Linux kernel license (GPL-2.0).
- [`appli/`](appli/): Small signature app.

These are the project's real tools, not an installer. Script messages are in French. Read before you run.

## Contributing

Did this help you port another phone, or did you find a mistake? Open an issue with your model and a log. Remove IMEI and serial numbers first. Please do not ask for the ROM.

## Credits

- **@dykssvayuuser** (dykss4ever): HyperOS 3.1 and HyperOS 4 ports for the POCO X3 Pro. None of this would exist without it.
- **Inkypen**: kernel and LineageOS for `andromeda`.
- **LineageOS**, **TWRP**, **erofs-utils**, **androguard**.

Independent project, not affiliated with Xiaomi. Code under the MIT license, except `vendor/fstab.vendor`, derived from LineageOS, and `hyperos4/noyau.patch` (GPL-2.0).
