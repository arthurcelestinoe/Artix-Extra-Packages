#!/usr/bin/env bash
# Bump hook shared by the ArtCraft Crafting Apps (wordcraft, deckcraft, ...).
# Their releases embed fixed commits of craft-fonts and craft-i18n, which the
# PKGBUILDs pin in _fonts and _i18n. After a version bump this reads the new
# commits from the upstream tree and updates whichever of the two the PKGBUILD
# has, so the checksums computed next are for the right tarballs.
# Usage (from scripts/bump.sh): craft-pins.sh <PKGBUILD> <srcdir>
set -euo pipefail
source "$(dirname "$0")/../lib.sh"

pkgbuild=${1:?usage: $0 <PKGBUILD> <srcdir>}
srcdir=${2:?usage: $0 <PKGBUILD> <srcdir>}
tree=$srcdir/$(pkgbuild_var "$pkgbuild" pkgname)-$(pkgbuild_var "$pkgbuild" pkgver)
[[ -d $tree ]] || die "upstream tree $tree not found"

# pin <variable> <commit> <where it came from>
pin() {
    # A missing or ambiguous value (several lines) fails here.
    [[ $2 =~ ^[0-9a-f]{40}$ ]] || die "could not read a single $1 commit from $3"
    sed -i "s/^$1=.*/$1=$2/" "$pkgbuild"
    [[ $(pkgbuild_var "$pkgbuild" "$1") == "$2" ]] || die "could not change $1 in $pkgbuild"
    echo "$1=$2 (from $3)"
}

if grep -q '^_fonts=' "$pkgbuild"; then
    pin _fonts "$(sed -n 's/^ *craft-fonts-ref: *\([0-9a-f]\{40\}\).*/\1/p' \
        "$tree/.github/workflows/release.yml" | sort -u)" .github/workflows/release.yml
fi
if grep -q '^_i18n=' "$pkgbuild"; then
    pin _i18n "$(tr -d '[:space:]' <"$tree/craft-i18n.rev")" craft-i18n.rev
fi
