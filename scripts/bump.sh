#!/usr/bin/env bash
# Updates a PKGBUILD to a new version: pkgver, pkgrel=1 and checksums.
# Usage: scripts/bump.sh <package> <version>
#
# A package whose PKGBUILD pins more than pkgver (for example, commits of
# other repositories that the upstream release embeds) can ship an executable
# "bump-hook" next to the PKGBUILD. It runs after pkgver changes and before
# the checksums, as: bump-hook <PKGBUILD> <srcdir>, where srcdir holds the new
# version's extracted sources (prepare() not run). It edits the PKGBUILD in
# place. Shared hooks live in scripts/hooks/.
set -euo pipefail
source "$(dirname "$0")/lib.sh"

pkg=${1:?usage: $0 <package> <version>}
ver=${2:?usage: $0 <package> <version>}
valid_pkg "$pkg" || die "package '$pkg' not found"

# pkgver can't contain "-", ":" or "/". If upstream uses those characters,
# adjust with from_pattern/to_pattern in .nvchecker.toml.
[[ $ver =~ ^[[:alnum:]._+]+$ ]] || die "'$ver' is not a valid pkgver"

dir=$(pkg_dir "$pkg")
pkgbuild=$dir/PKGBUILD
sed -i -E "s/^pkgver=.*/pkgver=$ver/; s/^pkgrel=.*/pkgrel=1/" "$pkgbuild"
[[ $(pkgbuild_var "$pkgbuild" pkgver) == "$ver" ]] || die "could not change pkgver in $pkgbuild"

# Downloads happen in a copy and we bring back only the PKGBUILD.
build=$(stage_package "$pkg")
trap 'rm -rf "$build"' EXIT

if [[ -x $dir/bump-hook ]]; then
    # The other pinned sources still have their old checksums, so skip the
    # check; the hook only reads the extracted tree.
    (cd "$build" && as_builder makepkg --nobuild --noprepare --nodeps \
        --skipchecksums --skippgpcheck)
    "$dir/bump-hook" "$build/PKGBUILD" "$build/src"
    # sed -i as root leaves a root-owned PKGBUILD that updpkgsums can't rewrite.
    if (( EUID == 0 )); then chown -R builder: "$build"; fi
fi

(cd "$build" && as_builder updpkgsums)
cp "$build/PKGBUILD" "$pkgbuild"

echo "$pkg updated to $ver"
