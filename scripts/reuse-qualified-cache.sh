#!/usr/bin/env bash
set -euo pipefail
# This exact release was successfully built, module-checked, and independently
# copied into a clean Nix store with signatures required. Reuse only identical
# outputs; kernel/profile changes fall through to a normal build.
tag=kernel-f56154a54f3dc523fcf4549b387443a1da851bb4-52427188467-1
url="https://github.com/essinghigh-org/nix-kernel-patches/releases/download/$tag"
key="$tag:WMz4tBoiBR7YKKobAZf5vh6MFeH4+KnSjiR6NW63/M0="
declare -a paths=(
  /nix/store/jkvnw17askwnnbmz4agnsbnp4gwph79n-linux-7.3.11
  /nix/store/vy1rc3vximhw7y247xdg694rqy1557ik-linux-7.3.11-modules
  /nix/store/6qknx3zv8g8zkdb1l58mkklmq946kyn1-linux-7.3.11-dev
  /nix/store/aacpnx66yz3a7852fw2fbpqshbl06c8y-zfs-kernel-2.4.5-7.3.11
)
attrs=(kernel kernelModules kernelDev zfs)
for i in "${!attrs[@]}"; do
  actual="$(nix eval --raw --no-write-lock-file ".#${attrs[$i]}.outPath")"
  if [[ "$actual" != "${paths[$i]}" ]]; then
    echo "Kernel outputs changed; compiling the new derivations."
    exit 0
  fi
done
# Stage a complete signed copy separately. If acquisition fails, none of its
# contents reach the build store and the ordinary source build remains viable.
scratch="$(mktemp -d)"
trap 'chmod -R u+w "$scratch" 2>/dev/null || :; rm -rf "$scratch"' EXIT
store="local?root=$scratch"
if ! nix copy --from "$url" --to "$store" --option trusted-public-keys "$key" --option require-sigs true "${paths[@]}"; then
  echo "::warning::Pinned cache acquisition failed; discarding staged contents and building from source."
  exit 0
fi
nix store verify --store "$store" --sigs-needed 1 --option trusted-public-keys "$key" "${paths[@]}"
nix copy --from "$store" --option extra-trusted-public-keys "$key" --option require-sigs true "${paths[@]}"
nix store verify --sigs-needed 1 --option trusted-public-keys "$key" "${paths[@]}"
