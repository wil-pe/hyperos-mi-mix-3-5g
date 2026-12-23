<div align="center">

**English** · [Français](technique.md) · [Español](tecnico.es.md)

</div>

# Under the hood

[← Back to the project](../README.md)

How a 2019 phone with a 4.14 kernel ends up running Android 17. Everything below was observed on one phone, a Mi MIX 3 5G (`andromeda`, Snapdragon 855). Offsets only match the builds named here.

## 1. What comes from where

| Partition | Source | Format | Size |
|---|---|---|---:|
| `system` | HyperOS 4 port, `vold` patched | erofs | 816 MiB |
| `system_ext` | HyperOS 4 port, plus Xiaomi apps from 3.1 | erofs | 1,025 MiB |
| `product` | HyperOS 4 port, untouched | ext4 | 2,993 MiB |
| `vendor` | LineageOS 23, patched | erofs | 535 MiB |
| `odm` | LineageOS 23 | | 1.6 MiB |
| `mi_ext` | HyperOS 4 port, device profile added | ext4 | 3.4 MiB |
| `boot` | Kernel built for this project | | 21 MiB |

The rule that holds it together: the top half (framework, apps) comes from HyperOS, and everything that talks to the hardware comes from LineageOS. Most bugs live on that border.

## 2. A kernel that lies, but only to some

Android 17 reads `uname` and decides what the kernel can do. This one says 4.14, yet its eBPF code (verifier, ring buffer, BTF) was brought up to the 5.10 level by its maintainer. The capability is there. Only the number is wrong.

Lying to everyone does not work: some native services rely on the base value. So the answer depends on who asks.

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

Tempted by a higher number? 5.15 is a trap. The loader then picks `bind4_inet4_bind_5_15_t`, and this verifier rejects it.

Full patch: [`hyperos4/noyau.patch`](../hyperos4/noyau.patch).

## 3. A policy that crashes the kernel

Android 17 policies include extended permissions for netlink messages (`nlmsg`). On 4.14, `services_compute_xperms_decision()` knows ioctls only, and its last `else` is a `BUG()`. A rule from the future is enough to stop the machine.

The fix ignores rules of an unknown kind. An ioctl check never needed them.

## 4. One instruction to keep the data

The first boot of HyperOS 4 ended in recovery with `enablefilecrypto_failed`, and an offer to wipe everything.

`/data` is encrypted with hardware-wrapped keys. To create one, `vold` asks the secure world for a key carrying a tag. HyperOS 4 sends the standard Android tag, `STORAGE_KEY`. The secure world of this phone dates from 2019 and only knows the Qualcomm one, `FBE_ICE`. Both are booleans, so swapping the number is enough.

```asm
; system/bin/vold, HyperOS 4.0.0.5.XOBCNXM, 0x51ca8
- 49 5a 80 52    mov  w9, #0x2d2     ; Tag::STORAGE_KEY  0x700002d2
+ 29 e9 87 52    mov  w9, #0x3f49    ; Tag::FBE_ICE      0x70003f49
```

The move from 3.1 to 4 then went through like an update, with apps and settings kept. It also required both ports to share the same platform signing keys and encryption settings. Do not assume this for another pair of ROMs, and keep a copy of the `metadata` partition first.

Tool: [`outils/vold_fbe.py`](../outils/vold_fbe.py).

## 5. The frozen logo

On HyperOS 3.1 the system was running behind a frozen logo. SurfaceFlinger was sending the 2.4 composer a command it did not know (`0x8000000`), and the composer rejected the entire frame instead of that one command. Every frame, forever.

```asm
; android.hardware.graphics.composer@2.4-service, 0x1760c
- e0 06 00 36    tbz  w0, #0, <failed to parse command>
+ 1f 20 03 d5    nop
```

One conditional branch removed: the unknown command is skipped and the rest of the frame is drawn.

## 6. SELinux domains nobody told the vendor about

Android 17 splits system apps by target SDK, hence `platform_app_36` and `priv_app_36`. The LineageOS vendor policy has never heard of them, so the home app was denied `/dev/ion`, could not allocate graphics memory, and died with `EGL_NOT_INITIALIZED`.

```lisp
(typepermissive platform_app_36)
(typepermissive priv_app_36)
```

This is a shortcut, not a clean fix: 598 domains are permissive today. Writing the real rules is the main piece of work left, and the reason this build should not hold sensitive data.

## 7. Editing a 150 MB app without changing its size

On 3.1 the camera app was patched in place, inside a partition already on the phone. That means the file must keep its exact length. The recipe:

1. Change the bytecode in the `.dex`, then recompute its SHA-1 and Adler-32.
2. Recompress it harder than the original so that it fits in the same slot, and pad the rest with zeros.
3. Update the CRC and sizes in both ZIP headers.
4. Write only the blocks that changed, about 7 MB instead of 3.8 GB.

The APK signature no longer matches the content. Android accepts that for an app on a system partition, never for one you install yourself.

## 8. Building Android partitions without root or mount

No loop device, no root, no Linux machine with the right kernel. [`outils/e2tar3.py`](../outils/e2tar3.py) reads the ext4 image directly, at an offset inside `super.img`, and streams a PAX tar with owners, modes and SELinux labels. Replacement files are swapped in on the way, and `mkfs.erofs` reads the stream.

```bash
python3 -I e2tar3.py super.img <offset> system/bin/vold=vold.fixed \
  | mkfs.erofs -zlz4hc,9 -C65536 --mount-point=/ --tar=f system.img
```

## 9. Growing a partition without rewriting the others

Adding the Xiaomi apps meant growing `system_ext`. Rebuilding the dynamic partition table normally moves everything, so 5.6 GB must be written again.

The allocator is deterministic: the same operations in the same order give the same layout. So the script replays the original list, then adds one last line.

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

The existing extents stay where they are and the extra space is taken after `product`. The script then compares SHA-256 hashes on the phone and rewrites only what differs, which also covers the case where this reasoning is wrong.

## 10. What is still open

- **SELinux:** replace the permissive domains with real rules.
- **NFC:** the HAL aborts when a write hits the chip in standby, then restarts.
- **Mobile network:** registration is refused by the carrier (cause 8) on 3.1 and on 4, which points to the SIM or the line. Calls and 5G remain unverified.
- **Display:** the brightness table is linear with an estimated maximum of 430 nits. A real measurement would be better.
- **About phone:** shows Snapdragon 860, inherited from the POCO X3 Pro. The chip is an 855.

[← Back to the project](../README.md)
