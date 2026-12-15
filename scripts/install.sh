#!/bin/zsh
# Installs build/Orbit.app as /Applications/Orbit.app (~/Applications/Orbit.app for a user who can't write to
# /Applications), has it create the Spotlight launchers for your orbits in ~/Applications/Orbit and links the orbit
# command into ~/.local/bin. A first install also creates ~/.config/orbit/orbits.json from the
# example. Pins the keys updates must be signed by. Runs only when no orbit runs, and replaces a release (the
# disk image) only when asked to with SWITCH=1, as Orbit built from source updates from this clone instead.
set -euo pipefail
cd "${0:A:h}/.."
source scripts/lib.sh

require_idle
refuse_switch

# The keys an update must be signed by (scripts/allowed_signers), one per line, pinned outside the clone ($signers),
# where no commit can change them. Only an install pins them, so a new key reaches this Mac by installing again.
# A placeholder, a line that is not a key, or a file with no key is refused before anything changes.
keys=(${(f)"$(grep -v -e '^[[:space:]]*#' -e '^[[:space:]]*$' scripts/allowed_signers 2>/dev/null || true)"})
valid=(${(M)keys:#*(ssh-ed25519|ssh-rsa|ecdsa-sha2-nistp*|sk-*) AAAA*})
if grep -q PLACEHOLDER scripts/allowed_signers 2>/dev/null; then
  print -u2 "  scripts/allowed_signers holds a placeholder, not the keys updates are signed by: nothing installed"
  exit 1
elif (( ! $#keys || $#valid != $#keys )); then
  print -u2 "  scripts/allowed_signers has no key, or a line that is not one: nothing installed"
  exit 1
fi

[[ -n $app ]] || { print -u2 "  $(unwritable): nothing installed"; exit 1 }

# One Orbit per Mac: another copy, downloaded or built from source, would share this one's launchers, orbit command
# and settings. Each one installed is replaced: the one in $app in place, any other moved to the Trash.
others=(${(f)"$(copies $app)"})
others=(${others:#})

# Never back to an older build by accident: a clone behind any Orbit installed here installs only when asked for
# with ORBIT_DOWNGRADE=1.
new=$(build_of build/Orbit.app)
for other in $app $others; do
  orbit_app $other || continue
  old=$(build_of $other)
  if (( new && old > new )) && [[ ${ORBIT_DOWNGRADE-} != 1 ]]; then
    print -u2 "  this clone builds Orbit build $new, older than build $old at ${other/#$HOME/~}: nothing installed." \
              "Update the clone with git pull, or run ORBIT_DOWNGRADE=1 make install to go back"
    exit 1
  fi
done
switching=false
for other in $app $others; do
  if orbit_app $other && [[ $(channel_of $other) == release ]]; then
    switching=true
    print "  switching from the release (build $(build_of $other)) at ${other/#$HOME/~} to Orbit built from source," \
          "which updates from this clone. Your orbits and settings stay."
  fi
done

first=false
if [[ ! -f $config ]]; then
  first=true
  mkdir -p $config:h
  sed "s|\"\\./orbits.schema.json\"|\"file://$PWD/orbits.schema.json\"|" orbits.example.json > $config
  print "  created   $config from the examples"
fi

lock
mkdir -p $signers:h
cp scripts/allowed_signers $signers.$$ && chmod 644 $signers.$$ && mv -f $signers.$$ $signers
print "  pinned    $#keys trusted update keys in ${signers/#$HOME/~}"
stop_agent
for other in $others; do retire $other; done
$switching && rm -rf $release_stage                       # the release's own updates (download.sh)
place build/Orbit.app
if ! linked; then
  print "  $command is not Orbit's, so the orbit command was not installed"
elif [[ :$PATH: != *:$command:h:* ]]; then
  print "  to use the orbit command, add its folder to your PATH: echo 'export PATH=\"\$HOME/.local/bin:\$PATH\"' >> ~/.zprofile"
fi
$first && open $app                                       # show the window after a first install
true
