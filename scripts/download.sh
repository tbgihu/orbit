#!/bin/zsh
# Updates of a downloaded Orbit: a release build (scripts/dmg.sh), which has no clone to build from. build.sh puts
# this script in Orbit.app, and the agent runs it from there as it runs scripts/update.sh for an Orbit built from
# source, with the same commands and exit statuses.
#
#   download.sh check     fetch the newest release's checksums; exits 10 when that release is newer than this
#                         Orbit, 3 when offline
#   download.sh prepare [--installed]
#                         fetch, and when the newest release is newer than this Orbit, download its disk image and
#                         unpack its Orbit.app into the stage. Nothing installed changes. Exits 3 when offline.
#                         --installed does nothing: there is no Siri support to add to a release build.
#   download.sh install [--after <pid>] [--installed] [<url>…]
#                         wait for <pid> (the agent) to exit, prepare again, which checks the release once more, put
#                         the new Orbit.app in place of this one, then hand it each <url>.
#   download.sh setup     pin the keys this Orbit.app carries when none are pinned yet, and link the orbit command
#                         to it. The agent runs this at launch when either is missing.
#
# Only signed releases come in. A release is SHA256SUMS, which names its disk image (Orbit-<version>-<build>.dmg)
# and that image's SHA-256, and SHA256SUMS.sig, an SSH signature of SHA256SUMS (`ssh-keygen -Y sign -n file`) by a
# key pinned on this Mac ($signers). The image must match its checksum, hold an Orbit.app of that build with a valid
# signature, and be newer than this Orbit: a release is never installed over a newer or the same build. Otherwise
# this says why in Orbit.log and in $stage/refused, which Settings shows, and installs nothing.
set -euo pipefail
readonly downloaded=1                                              # this kind's own stage (lib.sh)
source "${0:A:h}/lib.sh"
readonly bundle=${0:A:h:h:h}                                       # the Orbit.app this script is in
readonly downloads=$stage/download
export GIT_TERMINAL_PROMPT=0

# Pins the keys this Orbit.app carries when none are pinned: the keys of the Orbit you installed. Never replaces
# pinned keys, so no release can change them.
pin() {
  [[ -s $signers ]] && return
  mkdir -p $signers:h
  cp $bundle/Contents/Resources/allowed_signers $signers.$$ && chmod 644 $signers.$$ && mv -f $signers.$$ $signers
}

# Says why the newest release is not installed, in Orbit.log with <detail>, and in $stage/refused for Settings.
refuse() {
  print -r -- "Update not installed: $1" > $stage/refused
  print -r -- "  Update not installed: $1 ($2)"
}

# Downloads <file> of the newest release into $downloads, over the protocol of $releases alone, redirects too.
fetch() {
  local protocol="=${releases%%:*}"
  curl --fail --silent --show-error --location --proto $protocol --proto-redir $protocol --max-time 300 \
    --output $downloads/$1.part $releases/$1 2>/dev/null && mv -f $downloads/$1.part $downloads/$1
}

# Whether SHA256SUMS.sig is a good signature of SHA256SUMS by a pinned key, as a file (namespace "file").
signed() {
  local principal keygen=/usr/bin/ssh-keygen
  principal=$($keygen -Y find-principals -f $signers -s $downloads/SHA256SUMS.sig 2>/dev/null) || return 1
  $keygen -Y verify -f $signers -I ${principal%%$'\n'*} -n file -s $downloads/SHA256SUMS.sig \
    < $downloads/SHA256SUMS >/dev/null 2>&1
}

# Sets `target` to the newest release's disk image when it is newer than this Orbit (`have`, its build), and
# `hash` to its SHA-256. Leaves `target` empty otherwise, and says why when the release was refused.
latest() {
  mkdir -p $downloads
  touch $stage/checked
  rm -f $stage/refused
  pin
  have=$(plutil -extract CFBundleVersion raw $bundle/Contents/Info.plist)
  target=
  rm -f $downloads/SHA256SUMS $downloads/SHA256SUMS.sig
  if ! fetch SHA256SUMS; then
    offline=1
    print "  could not download the newest release's checksums"
    return
  fi
  { fetch SHA256SUMS.sig && signed } || { refuse "not signed by a trusted key." "SHA256SUMS"; return }
  local images=(${(f)"$(grep -E '^[0-9a-f]{64}  Orbit-[0-9.]+-[0-9]+\.dmg$' $downloads/SHA256SUMS || true)"})
  (( $#images == 1 )) || { refuse "the release names no single Orbit disk image." "SHA256SUMS"; return }
  hash=${images[1]%%  *}
  local image=${images[1]#*  }
  local build=${${image%.dmg}##*-}
  (( build > have )) && target=$image
  true
}

# Unpacks Orbit.app from <image> into the stage, once the image matches `hash` and holds an Orbit.app of its build
# whose signature is valid. Says why not otherwise.
unpack() {
  local image=$downloads/$1 build=${${1%.dmg}##*-} mount=$stage/mount
  rm -rf $stage/Orbit.app $stage/commit
  if [[ ${$(shasum -a 256 $image)[1]} != $hash ]]; then
    rm -f $image
    refuse "not signed by a trusted key." "$1 does not match SHA256SUMS"
    return 1
  fi
  [[ -d $mount ]] && { hdiutil detach -quiet $mount 2>/dev/null || true }
  rm -rf $mount
  hdiutil attach -quiet -nobrowse -noautoopen -readonly -mountpoint $mount $image 2>/dev/null \
    && { ditto $mount/Orbit.app $stage/Orbit.app || true; hdiutil detach -quiet $mount || true }
  local plist=$stage/Orbit.app/Contents/Info.plist
  if [[ $(plutil -extract CFBundleIdentifier raw $plist 2>/dev/null) != $identifier \
        || $(plutil -extract CFBundleVersion raw $plist 2>/dev/null) != $build \
        || $(channel_of $stage/Orbit.app) != release ]] \
     || ! codesign --verify --strict $stage/Orbit.app 2>/dev/null; then
    rm -rf $stage/Orbit.app
    refuse "the release's disk image holds no valid Orbit.app of its build." "$1"
    return 1
  fi
  identity $stage/Orbit.app > $stage/commit
}

check() {
  local target have hash
  latest
  if [[ -z $target ]]; then print "  up to date (build $have)"; return 0; fi
  print "  available $target"
  return 10
}

prepare() {
  local target have hash
  latest
  if [[ -z $target ]]; then
    rm -rf $stage/Orbit.app $stage/commit
    print "  up to date (build $have)"
    return
  fi
  print "  downloading $target"
  for old in $downloads/*.dmg(N); do [[ $old:t == $target ]] || rm -f $old; done
  if [[ ! -f $downloads/$target ]] && ! fetch $target; then
    offline=1
    print "  could not download $target"
    return
  fi
  unpack $target || return 0
  print "  ready     $(<$stage/commit)"
}

install() {
  if [[ ${1-} == --after ]]; then
    await_exit $2
    shift 2
  fi
  [[ ${1-} == --installed ]] && shift
  offline=0
  # Checked again, whatever an earlier prepare found: only a release newer than this Orbit, matching its signed
  # checksums, is put in place.
  prepare
  if [[ -d $stage/Orbit.app ]]; then
    if [[ ! -w $bundle:h ]]; then
      print "  could not replace $bundle: its folder is not writable by $USER, so kept this build"
    else
      rm -rf $bundle.old
      mv $bundle $bundle.old
      mv $stage/Orbit.app $bundle
      rm -rf $bundle.old $stage/commit
      $lsregister -f $bundle
      $bundle/Contents/MacOS/Orbit internal sync || true
      link_command $bundle
      print "  installed Orbit build $(plutil -extract CFBundleVersion raw $bundle/Contents/Info.plist)"
    fi
  fi
  for url in $@; do open -g -a $bundle $url; done
}

case ${1-} in
  prepare) lock; offline=0; prepare; exit $(( offline ? 3 : 0 )) ;;     # 3: could not reach the releases
  check) lock; offline=0; check && rc=0 || rc=$?; (( offline )) && exit 3; exit $rc ;;   # 10: one is available
  install) shift; lock; install $@ ;;
  setup) pin; link_command $bundle ;;
  *) print -u2 "usage: download.sh [check | prepare [--installed] | install [--after <pid>] [--installed] [<url>…] | setup]"
     exit 64 ;;
esac
