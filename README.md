# Nix kernel patches

Small, version-qualified kernel patch sets for NixOS. Patch profiles contain an ordered `boot.kernelPatches` list, separate from the build and qualification machinery. This repository contains no machine-specific configuration, secrets or deployment automation.

## Experimental profile: Xe DG2 WOPCM

**Target:** x86_64 Linux 6.18.71, with Nixpkgs pinned in `flake.lock` and OpenZFS 2.4.5. The patch-touched source files are also identical in 6.18.70. This is a candidate for Intel Arc Alchemist (DG2) runtime-resume failures while programming GuC WOPCM, not a confirmed hardware fix.

| Order | Based on upstream commit | Adaptation |
|---|---|---|
| 1 | [17615c99ccc8](https://github.com/torvalds/linux/commit/17615c99ccc8e20c90b370474099b1c3175768da) — use HW WOPCM size | Cache DG2 tile size from hardware before GGTT init; use it for DG2 GGTT, stolen memory, and WOPCM sizing. Preserve the 6.18 path on other platforms and VFs. |
| 2 | [4d7e1f065889](https://github.com/torvalds/linux/commit/4d7e1f065889efc1c93db29555aaae6788a1e418) — simplify GuC WOPCM programming | On DG2, move resume/reset programming into `xe_uc_load_hw`, after sanitization and before firmware upload; preserve existing layout checks, module structure, and error propagation. |

Both upstream commits are by Daniele Ceraolo Spurio (Intel), reviewed by Matt Roper. These are **limited backports**, not clean cherry-picks: the upstream series targets a newer Xe driver, differs in tile structs and GGTT APIs, and removes checks which this profile intentionally retains. The original driver-file licensing applies to the corresponding patch hunks.

## Qualification

```sh
nix build --no-write-lock-file .#sourceCheck
nix build --no-write-lock-file .#kernel .#kernelModules .#kernelDev .#zfs
```

The first command checks sequential application to the pinned kernel source. The second builds the NixOS-patched kernel, modules (including Xe), and the matching OpenZFS kernel module. CI runs on GitHub-hosted runners on pushes to repository-owned branches (not fork PRs). After the exact module checks pass, it publishes a signed binary cache as a prerelease, using a unique per-run signing key that is destroyed after use. No deployment occurs.

Use the patch files only on the qualified baseline or requalify a new kernel version. Compile success does not establish functioning GPU resume on physical hardware.

Before a physical trial: preserve the existing boot entry, keep firmware constant, ensure storage and console access, build the complete target closure, and perform an attended boot. Verify the actual booted kernel, ZFS module and pool health; repeat runtime suspend/resume and media encoder/decoder tests, compare power and kernel logs, and roll back if stability regresses. Never deploy or reboot unattended from this repository.

## Consuming the flake and cache

Pin the repository to the exact qualified commit (not a floating branch), and import `nixosModules.xe-dg2-wopcm-6_18` in the consumer's NixOS modules. The module pins the source kernel package set to this flake and asserts the exact kernel and ZFS derivation identities. It does not copy patches into the consumer or change firmware or boot parameters.

Each successful build publishes a unique prerelease named `kernel-<commit>-<run-id>-<attempt>`. Its `manifest.json` lists the exact output paths and per-run cache public key. Verify the release tag, commit, successful run and manifest through GitHub before explicitly trusting the key. Use the release asset root as a Nix substituter, i.e. `https://github.com/essinghigh-org/nix-kernel-patches/releases/download/<tag>`. Pin the verified key and cache URL in the consumer; retain the normal NixOS cache for dependencies. A flake alone reuses the recipe, not the compiled binaries. The release cache is what avoids rebuilding them.
