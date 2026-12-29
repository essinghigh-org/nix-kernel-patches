# Nix kernel patches

Small, version-qualified kernel patch sets for NixOS. Profiles contain an ordered `boot.kernelPatches` list, separate from qualification and cache export. This repository contains no machine-specific configuration, secrets or deployment automation.

## Experimental profile: Xe DG2 WOPCM (Linux 7.3)

**Target:** x86_64 Linux 7.3.11, with Nixpkgs pinned in `flake.lock` and OpenZFS 2.4.5. Candidate Intel Arc Alchemist (DG2) backports for firmware WOPCM initialization faults. Not a confirmed physical-hardware fix.

| Order | Based on upstream commit | Adaptation |
|---|---|---|
| 1 | [17615c99ccc8](https://github.com/torvalds/linux/commit/17615c99ccc8e20c90b370474099b1c3175768da) — use hardware WOPCM size | Cache DG2 tile size before GGTT initialization; use it for GGTT, stolen memory and GuC WOPCM. Preserve 7.3 sizing for other platforms and VFs. |
| 2 | [4d7e1f065889](https://github.com/torvalds/linux/commit/4d7e1f065889efc1c93db29555aaae6788a1e418) — simplify GuC WOPCM programming | On DG2, move full reset/resume programming into `xe_uc_load_hw`, after sanitization and before firmware upload. Preserve existing layout checks, module structure and error propagation. Leave the lightweight 7.3 D3hot runtime resume path unchanged. |

Both upstream commits are by Daniele Ceraolo Spurio (Intel), reviewed by Matt Roper. These are limited backports, not clean cherry-picks: newer Xe code differs in GGTT probing and tests, and removes checks which this legacy DG2 profile intentionally preserves. The original driver-file licensing applies to the patch hunks. The commits are in mainline for Linux 7.5, not 7.3.

The historical `profiles/xe-dg2-wopcm-6.18` contains an earlier backport built successfully with Linux 6.18.71 and OpenZFS 2.4.5; its CI module inspection accidentally selected a certificate, so no signed binary cache was exported and no complete qualification or hardware test is claimed. This flake now builds the 7.3 profile only.

## Qualification

```sh
nix build -L --no-write-lock-file .#sourceCheck
nix build -L --no-write-lock-file .#kernel .#kernelModules .#kernelDev .#zfs
```

The first command checks sequential application to the exact pinned source. The second builds the NixOS-patched kernel with Xe modules, development files and the matching OpenZFS module. CI streams build logs and checks the actual module files, never certificate sidecars. It exports signed binary cache assets even if module verification fails, but only publishes a prerelease when every check passes. Builds run on GitHub-hosted runners on pushes to repository-owned branches (not fork PRs), with unique ephemeral per-run signing keys. No install or reboot occurs.

## Consuming the flake and cache

Pin the exact qualified commit, not a floating branch. Import `nixosModules.xe-dg2-wopcm-7_3` into the consumer's NixOS modules. It pins the kernel package set to this flake and asserts exact kernel and ZFS derivation identities. It does not change firmware or boot parameters.

A successful build publishes a unique prerelease named `kernel-<commit>-<run-id>-<attempt>`. The `manifest.json` lists exact output paths and the per-run public key. Verify the release tag, commit, successful exact run and manifest through GitHub before explicitly trusting that key. The release asset root as a Nix substituter is `https://github.com/essinghigh-org/nix-kernel-patches/releases/download/<tag>`. Pin the verified URL/key in the consumer; retain the normal NixOS cache for dependencies. A flake shares the recipe, the signed cache shares the binaries. Draft releases are not qualified or suitable for deployment.

Before physical testing: preserve the existing boot entry, keep firmware constant, ensure storage and independent recovery access, build the complete target closure and perform an attended boot. Confirm booted kernel, module versions and pool health. Repeat runtime suspend/resume and real hardware encoder/decoder tests, compare power and kernel logs, and roll back if stability regresses. Do not deploy or reboot unattended from this repository.
