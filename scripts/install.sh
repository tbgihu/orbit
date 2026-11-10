#!/bin/zsh
# Installs build/Orbit.app as ~/Applications/Orbit/Orbit.app, has it create the Spotlight launchers for your orbits
# and links the orbit command into ~/.local/bin. A first install also creates ~/.config/orbit/orbits.json from the
# example. Pins the keys updates must be signed by. Runs only when no orbit runs.
set -euo pipefail
cd "${0:A:h}/.."
source scripts/lib.sh

require_idle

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
place build/Orbit.app
if ! linked; then
  print "  $command is not Orbit's, so the orbit command was not installed"
elif [[ :$PATH: != *:$command:h:* ]]; then
  print "  to use the orbit command, add its folder to your PATH: echo 'export PATH=\"\$HOME/.local/bin:\$PATH\"' >> ~/.zprofile"
fi
$first && open $app                                       # show the window after a first install
true
