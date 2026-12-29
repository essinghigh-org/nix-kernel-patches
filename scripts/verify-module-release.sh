#!/usr/bin/env bash
set -euo pipefail

kernel_modules=$1
zfs_package=$2
kernel_release=$3
zfs_release=$4

find_module() {
  local package=$1
  local name=$2
  local root="$package/lib/modules/$kernel_release"
  local -a matches
  test -d "$root"
  mapfile -d '' -t matches < <(find "$root" \( \
    -name "$name.ko" -o -name "$name.ko.xz" -o \
    -name "$name.ko.zst" -o -name "$name.ko.gz" \
    \) -print0)
  if [[ "${#matches[@]}" -ne 1 || ! -f "${matches[0]:-}" ]]; then
    printf 'Expected exactly one %s kernel module under %s, found %s\n' "$name" "$root" "${#matches[@]}" >&2
    return 1
  fi
  printf '%s\n' "${matches[0]}"
}

xe=$(find_module "$kernel_modules" xe)
zfs=$(find_module "$zfs_package" zfs)
for module in "$xe" "$zfs"; do
  version=$(modinfo -F vermagic "$module")
  printf '%s: %s\n' "$module" "$version"
  [[ "${version%% *}" == "$kernel_release" ]]
done
version=$(modinfo -F version "$zfs")
printf 'ZFS version: %s\n' "$version"
[[ "$version" == "$zfs_release" || "$version" == "$zfs_release"-* ]]
