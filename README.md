<p align="center"><img src="docs/images/banner.webp" alt="HyperOS 3.1 on the Xiaomi Mi MIX 3 5G, from Android 9 to Android 16, with two real screenshots: home screen and About phone" width="100%"></p>

<div align="center">

**English** · [Français](README.fr.md) · [Español](README.es.md)

</div>

# HyperOS 3.1 (Android 16) on the Xiaomi Mi MIX 3 5G

![Android 16](https://img.shields.io/badge/Android-16-3DDC84?logo=android&logoColor=white) ![HyperOS 3.1](https://img.shields.io/badge/HyperOS-3.1-FF6900) ![andromeda](https://img.shields.io/badge/device-andromeda-5F8FF0) [![MIT](https://img.shields.io/badge/license-MIT-lightgrey)](LICENSE)

A 2019 phone that shipped with Android 9, now running HyperOS 3.1, slider included. This repository holds the tools, the patches and the full log of what broke and why.

By [William M.](https://www.linkedin.com/in/william-moulin), with the help of Claude (Anthropic).

> [!WARNING]
> **This can brick your phone.** For `andromeda` (Mi MIX 3 **5G**) only, never for the 4G model (`perseus`). Back up EFS, persist, boot and the partition table first. No warranty.

> [!NOTE]
> **No ROM is distributed here.** HyperOS belongs to Xiaomi. You get the method, not a ready-to-flash image.

| Home | About phone | Settings | Camera |
|:---:|:---:|:---:|:---:|
| <img src="docs/images/home.webp" alt="HyperOS 3.1 home screen on the Mi MIX 3 5G, with clock, weather widget and apps" width="200"> | <img src="docs/images/about.webp" alt="About phone screen: Mi MIX 3 5G, HyperOS 3.0.302.0, Android 16, Build by William M." width="200"> | <img src="docs/images/settings.webp" alt="HyperOS 3.1 Settings in dark mode, in French, with Wi-Fi and Bluetooth on" width="200"> | <img src="docs/images/camera.webp" alt="Xiaomi camera app previewing a watch with the rear camera" width="200"> |

## What works

| Feature | Status |
|---|---|
| Boot, Wi-Fi, Bluetooth, SIM, sound, vibration, charging | ✅ |
| Rear and front cameras | ✅ |
| Slider: open for the front camera, close to leave | ✅ |
| Fingerprint reader | ✅ |
| 5G, GPS, NFC, battery life | ⏳ not tested in daily use yet |
| System updates (OTA) | ⛔ never install them |

Tested on a single phone, December 2026.

**Security.** This is not a hardened system: many SELinux domains are still permissive and the bootloader is unlocked. Keep banking apps and your main account off it for now.

## How it fits together

```mermaid
flowchart LR
  A["HyperOS 3.1 port<br/>for POCO X3 Pro"] -->|"system, product"| D["HyperOS 3.1<br/>on Mi MIX 3 5G"]
  B["LineageOS 23<br/>for Mi MIX 3 5G"] -->|"kernel, drivers"| D
  C["Patches<br/>from this repo"] --> D
```

## Debugging log

The most useful part if you are porting HyperOS to another device.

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
- [`appli/`](appli/): Small signature app.

These are the project's real tools, not an installer. Script messages are in French. Read before you run.

## Contributing

Did this help you port another phone, or did you find a mistake? Open an issue with your model and a log. Remove IMEI and serial numbers first. Please do not ask for the ROM.

## Credits

- **@dykssvayuuser** (dykss4ever): HyperOS 3.1 port for the POCO X3 Pro. None of this would exist without it.
- **Inkypen**: kernel and LineageOS for `andromeda`.
- **LineageOS**, **TWRP**, **erofs-utils**, **androguard**.

Independent project, not affiliated with Xiaomi. Code under the MIT license, except `vendor/fstab.vendor`, derived from LineageOS.
