# ZTE G7615AV5 ZWRT builder

Builds [fxfall/ZWRT](https://github.com/fxfall/ZWRT) (ImmortalWrt 25.12, Linux 7.3, ZTE
ZX279133/ZX279132 support) for one ZTE ZXHN G7615AV5 (China Mobile FTTR gateway, `vid=104`),
from source on GitHub Actions, in two editions from one build: **lite**, upstream's own package
set and nothing else, and **full**, the same plus the packages in `config/full.txt`.

It exists so the image comes from a build anyone can read end to end: the
[vhu231/ZWRT-G7615AV5](https://github.com/vhu231/ZWRT-G7615AV5) toolkit flashes this board well,
but ships prebuilt firmware committed to its repo, and its Full edition adds six third-party feeds
(iStore, linkease, jjm2473). The full edition here takes packages only from the feeds upstream
pins in `feeds.conf.default`.
This repo builds the image and the two helper binaries that toolkit uploads, and publishes them as
a GitHub release; flashing is left to the toolkit's scripts.

Run it from the Actions tab (`Build firmware` → `Run workflow`). A weekly schedule also builds
whenever upstream `next` has a commit that has no release here yet.

Every run, including the weekly ones that skip the build, rewrites the line below and commits it.
That commit is what keeps GitHub from disabling the schedule after 60 days without activity.

<!-- last-run -->
Last run: firmware success, release success, upstream aae414d590e26b1a2392dc7334a0c8bc7e092f29, [run #1](https://github.com/seiry/g7615av5-zwrt-builder/actions/runs/49914881366) (workflow_dispatch) at 2026-12-16 23:24 UTC
<!-- /last-run -->

## What is built

| Asset | From |
| --- | --- |
| `lite-*-zte_g7615av5-squashfs-sysupgrade.bin` | Upstream at the release's commit, profile `zte_g7615av5`, upstream's device package set |
| `lite-*-zte_g7615av5-initramfs*.itb` | Same build; the RAM image the first flash boots before `sysupgrade`, for either edition |
| `full-*-zte_g7615av5-squashfs-sysupgrade.bin` | A second pass over the same tree with `config/full.txt` added: ZWRT's IPTV, audit, Prism, FlowProxy and Lumen apps, ttyd, DDNS, UPnP, WOL, usteer, USB storage with automount and Samba, zram, a few CLI tools |
| `mtd_flash_aarch64` | `tools/mtd_flash.c`, copied from vhu231/ZWRT-G7615AV5@bdad231 (MIT, `tools/mtd_flash.LICENSE`), static aarch64 build |
| `zteOnu-{windows-amd64,darwin-arm64,linux-amd64}` | [Septrum101/zteOnu@84ff7b43](https://github.com/Septrum101/zteOnu/tree/84ff7b43d3b73b230e811d86ed360c229f422db4), the V3 webFac protocol commit (AGPL-3.0). vhu231's `zteOnu.exe` carries the same `vcs.revision` and `vcs.modified=false` in its Go build info |
| `config-{lite,full}.buildinfo`, `{lite,full}-*.manifest`, `firmware.txt`, `sha256sums` | The final `.config` of each pass, the package lists, the verify output, checksums of every asset |

Left out of `config/full.txt` on purpose: iStore, Diskman, FileTransfer and Argon (third-party
feeds only), CIFS (needs a `fs.mk` fix on top of upstream at `aae414d`), and `luci-app-fwupdate`
(it upgrades from another project's releases). Prism downloads a mihomo or sing-box core from
that project's GitHub release when you install one from its page, checked against the release's
SHA-256 list; FlowProxy downloads rule lists, some through GitHub mirrors (`ghfast.top`,
`gh-proxy.com`). Neither is in the image until you ask for it.

Upstream rewrites its history: a commit tested on hardware can later be on no branch at all.
The build therefore fetches the exact commit by SHA, which GitHub still serves, and a release tag
carries the first 10 characters of it.

## What the build checks

| Gate | Where |
| --- | --- |
| The fetched commit is the one resolved, and no `feeds.conf` overrides the pinned feeds | `Fetch upstream source`, `Update feeds` |
| Only `zte_g7615av5` is selected; NPU, flow offload, PON, ZX279201 and MT7916 drivers, Wi-Fi calibration, PON tools and (lite) the initramfs image survive `make defconfig`; so does every package in `config/full.txt`, checked before the lite build starts | `scripts/make-config.sh` |
| After feeds and config, `git status` of the source tree is empty: nothing was patched on top of upstream | `Source tree matches upstream` |
| The sysupgrade image has `sysupgrade-zte_g7615av5/{kernel,root}` and its metadata lists `zte,g7615av5`, so no `-F` is needed; kernel and initramfs are FIT images | `scripts/verify-image.sh` |
| The board's drivers, and in full every package in `config/full.txt`, are in the image's apk database | `scripts/verify-image.sh` |
| The lite initramfs is at most 20 MiB, the window the toolkit's first-flash `bootcmd` reads | `scripts/verify-image.sh` |

## What stays binary

Building from source does not remove the blobs upstream itself carries: the NPU microcode
`package/firmware/zte/flies/zx279133-npu.bin` (copied into the kernel as `mcode_intel.bin`),
the MT7916 Wi-Fi firmware, and the Wi-Fi calibration read at boot from the board's own `wlan`
partition.

## Toolchain cache

Host tools and the cross toolchain are cached as `staging_dir/host` and `staging_dir/toolchain-*`
under a key made of the git trees of upstream's `tools/`, `toolchain/` and `include/`, the zte
target Makefile, the toolchain options in `.config` and the runner image. Only an exact key is
restored. On a hit, the build drops the tools and toolchain prerequisites from the top-level
`Makefile` so they are not rebuilt, and fails if upstream's `Makefile` no longer matches that
edit. On a miss, the toolchain is built and saved before the packages, so a later failure does
not lose it. GitHub evicts a cache after 7 days without use.

Set `release` to false in `Run workflow` to test a change without publishing a release.

## Flashing with the vhu231 toolkit

The toolkit's `scripts/flash_g7615av5.py` picks the initramfs from `<fw-dir>/lite/` and the
sysupgrade image from `<fw-dir>/<edition>/` by glob, taking the last match in sort order, so
never mix these files into the toolkit's own `firmware/`. Download a release into its own
directory, check `sha256sums`, and point the script at it:

```text
release/
  lite/lite-*-zte_g7615av5-initramfs.itb          (both editions boot this first)
  lite/lite-*-zte_g7615av5-squashfs-sysupgrade.bin
  full/full-*-zte_g7615av5-squashfs-sysupgrade.bin
  mtd_flash_aarch64
  zteOnu-windows-amd64.exe
```

```powershell
python scripts\flash_g7615av5.py --edition full --fw-dir C:\path\release `
  --mtd-flash C:\path\release\mtd_flash_aarch64 --zteonu C:\path\release\zteOnu-windows-amd64.exe
```

Use `--edition lite` for the lite image; `full/` can then be left out.
Its README covers the network setup, the full partition backup it takes first, and TTL
recovery. `verify-image.sh` also enforces the script's 20 MiB limit on the initramfs.

## Layout

| Path | What it is |
| --- | --- |
| `config/full.txt` | Packages the full edition adds on top of upstream's device set. |
| `scripts/make-config.sh` | Writes `.config` for the one device and checks what `defconfig` kept. |
| `scripts/verify-image.sh` | The image gates above. |
| `scripts/stage-edition.sh` | Copies one edition's images into the release as `<edition>-<name>`. |
| `scripts/record-last-run.sh` | Rewrites the last-run line above. |
| `tools/mtd_flash.c` | The NAND writer the toolkit runs on the ONU during the first flash. |

## Verifying a download

Releases are immutable: once published, a release's tag and files can no longer be changed or
deleted ([immutable releases](https://docs.github.com/en/code-security/supply-chain-security/understanding-your-software-supply-chain/immutable-releases),
on for releases published from 2026-12-17). Every file a run publishes is also signed with this
workflow's identity through
[artifact attestations](https://docs.github.com/en/actions/concepts/security/artifact-attestations)
(Sigstore, public transparency log), so a download can be traced to the run that built it:

```sh
gh attestation verify <file> -R seiry/g7615av5-zwrt-builder          # built by this repo's workflow
gh release verify <tag> -R seiry/g7615av5-zwrt-builder               # the release is immutable and attested
gh release verify-asset <tag> <file> -R seiry/g7615av5-zwrt-builder  # the file belongs to that release
```
