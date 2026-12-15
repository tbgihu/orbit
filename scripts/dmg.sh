#!/bin/zsh
# `make dmg`: the files of a GitHub release of this commit, in build/release:
#
#   Orbit-<version>-<build>.dmg   Orbit.app, a release build (`ORBIT_RELEASE` in build.sh), beside a link to
#                                 /Applications to drag it onto
#   SHA256SUMS                    the disk image's SHA-256, as `shasum -a 256 -c` reads it
#   SHA256SUMS.sig                an SSH signature of SHA256SUMS, made with the key git signs commits with
#                                 (user.signingkey), as `ssh-keygen -Y sign -n file` makes it
#
# A downloaded Orbit installs a release only when SHA256SUMS.sig verifies against the keys it pinned
# (scripts/download.sh), so this refuses to finish unless the signature verifies against scripts/allowed_signers.
# It builds only a committed tree, whose Orbit.app is the same, byte for byte, every time: its commit, build number
# and code are all the commit's. Nothing installed changes.
set -euo pipefail
cd "${0:A:h}/.."
source scripts/lib.sh

readonly out=build/release
fail() { print -u2 "  $1: no release made"; exit 1 }

[[ -z $(git status --porcelain 2>/dev/null) ]] || fail "this clone has changes that are not committed"
grep -q PLACEHOLDER scripts/allowed_signers && fail "scripts/allowed_signers holds a placeholder, not the release keys"
key=$(git config user.signingkey) || fail "no signing key is configured (git config user.signingkey)"
[[ $key == key::* ]] && { tmp=$(mktemp); print -r -- ${key#key::} > $tmp; key=$tmp }    # a literal public key

ORBIT_RELEASE=1 scripts/build.sh
readonly version=$(plutil -extract CFBundleShortVersionString raw build/Orbit.app/Contents/Info.plist)
readonly build=$(plutil -extract CFBundleVersion raw build/Orbit.app/Contents/Info.plist)
readonly image=Orbit-$version-$build.dmg

rm -rf $out
mkdir -p $out/Orbit
mv build/Orbit.app $out/Orbit/
ln -s /Applications $out/Orbit/Applications
hdiutil create -quiet -volname Orbit -srcfolder $out/Orbit -fs HFS+ -format UDZO -ov $out/$image
rm -rf $out/Orbit
(cd $out && shasum -a 256 $image > SHA256SUMS)
# ssh-keygen signs with the key's private half, or with the agent that holds it when given the public half.
ssh-keygen -q -Y sign -n file -f $key $out/SHA256SUMS 2>/dev/null || fail "ssh-keygen could not sign with $key"
principal=$(ssh-keygen -Y find-principals -f scripts/allowed_signers -s $out/SHA256SUMS.sig 2>/dev/null) \
  && ssh-keygen -Y verify -f scripts/allowed_signers -I ${principal%%$'\n'*} -n file -s $out/SHA256SUMS.sig \
       < $out/SHA256SUMS >/dev/null 2>&1 \
  || { rm -rf $out; fail "user.signingkey is not one of the keys in scripts/allowed_signers" }
print "  made      $out/$image, SHA256SUMS and SHA256SUMS.sig, signed by ${principal%%$'\n'*}"
