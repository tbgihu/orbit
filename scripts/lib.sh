# Shared by the scripts (sourced), and the one place that names what Orbit installs and where.

# Where Orbit.app is installed, built from source and downloaded alike: Applications, which an administrator can
# write to without sudo, else the Applications folder in the home folder for a user who can't. Only these two
# folders are looked in for another copy (`copies`).
readonly applications=(/Applications ~/Applications)
readonly app=$(for folder in $applications; do
  [[ -w $folder || ! -e $folder && -w $folder:h ]] && { print -r -- $folder/Orbit.app; break }
done)
readonly launchers=~/Applications/Orbit                   # the Spotlight launchers, in a folder of their own
readonly former=$launchers/Orbit.app                      # an Orbit built from source installed beside its launchers
readonly command=~/.local/bin/orbit                       # the orbit command: a link to the app's executable
readonly config=~/.config/orbit/orbits.json
readonly logs=~/Library/Logs/Orbit
readonly caches=~/Library/Caches/Orbit
# Where an update is prepared before it is installed, a folder for each channel, so neither finds the other's:
# Orbit built from source (update.sh), and a downloaded Orbit (download.sh, which sets `downloaded` first).
readonly source_stage=$caches/update release_stage=$caches/release
readonly stage=${${downloaded:+$release_stage}:-$source_stage}
readonly installing=$caches/install.lock                  # one installer or updater at a time, of either kind
readonly unsupported=$caches/unsupported                  # the version of Xcode that could not add Siri support
readonly offered=$caches/xcode-offered                    # make install has offered Xcode once, so it won't ask again
readonly verdict=$caches/xcode                            # what `xcode` last found, which Orbit reads
readonly signing=~/Library/"Application Support"/Orbit/signing
readonly keychain=$signing/orbit.keychain-db
# The keys an update must be signed by: scripts/allowed_signers as `make install` found it (install.sh), or as the
# downloaded Orbit.app first brought it (download.sh), kept here outside the clone and the app, so no update can
# change them.
readonly signers=$signing:h/allowed_signers
# Where a downloaded Orbit (a release build, scripts/dmg.sh) gets its updates: the newest GitHub release's files.
readonly releases=https://github.com/tbgihu/orbit/releases/latest/download
readonly identifier=io.github.tbgihu.orbit
readonly runtime=${$(getconf DARWIN_USER_TEMP_DIR)%/}/$identifier     # Orbit's, whatever $TMPDIR says
readonly lsregister=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
readonly xcode_store=macappstores://apps.apple.com/app/id497799835
# Apple's Worldwide Developer Relations G3 certificate, which signs Apple Development certificates, from
# apple.com/certificateauthority. Public, valid until 2030; build.sh copies it next to this file in Orbit.app.
# SHA-256 DC:F2:18:78:C7:7F:41:98:E4:B4:61:4F:03:D6:96:D8:9C:66:C6:60:08:D4:24:4E:1B:99:16:1A:AC:91:60:1F.
readonly intermediate=${${(%):-%x}:A:h}/AppleWWDRCAG3.cer

# What Orbit itself needs of the above, by its Info.plist key (Sources/Build.swift). build.sh writes them, so
# nothing is named twice. Paths in the home folder are written relative to it.
readonly shared=(OrbitIdentifier $identifier OrbitConfig $config OrbitApp $applications[1]/Orbit.app
                 OrbitFallback $applications[2]/Orbit.app OrbitLaunchers $launchers OrbitStage $stage
                 OrbitInstalling $installing OrbitLogs $logs OrbitLSRegister $lsregister OrbitXcode $xcode_store
                 OrbitXcodeVerdict $verdict OrbitCommand $command OrbitSigners $signers)

# One installer or updater at a time (shlock removes a lock whose process is gone).
lock() {
  mkdir -p $caches
  local tries=0
  until shlock -f $installing -p $$; do
    (( ++tries > 1200 )) && { print -u2 "  another install or update is running"; exit 1 }
    sleep 0.1
  done
}
# Releases the lock when the script ends, if it holds it. Set here, at the top level, since an EXIT trap set in a
# function fires as soon as that function returns.
trap '[[ -f $installing && $(<$installing) == $$ ]] && rm -f $installing' EXIT

# What tells the build at <Orbit.app> from another: its commit, without the "+" of local changes, then " intents"
# when it has Siri support, that is the intents' metadata and a signature with a Team ID (`development_identity`).
# Nothing when there is no app there.
identity() {
  local commit siri=
  commit=$(plutil -extract OrbitCommit raw $1/Contents/Info.plist 2>/dev/null) || return 0
  [[ $(plutil -extract OrbitIntents raw $1/Contents/Info.plist 2>/dev/null) == true \
     && $(codesign -dv $1 2>&1) == *$'\n'TeamIdentifier=[A-Z0-9]* ]] && siri=" intents"   # else "not set"
  print -r -- ${commit%+}$siri
}

# The identity of the installed Orbit (`installed_app`).
installed() { identity $(installed_app) }

# The keychains macOS searches for you, one path per line.
keychains() { security list-keychains -d user | sed 's/^ *"//; s/"$//' }

# The identity build.sh signs Orbit with when there is one: an Apple Development certificate, which Xcode creates
# for any Apple Account. Its Team ID is what macOS requires of an app before it runs the app's intents for Siri,
# Shortcuts and Spotlight. Prints its SHA-1 hash, then its name, the lowest hash when there are several, so every
# build picks the same one. Returns 1 when there is none: build.sh then signs with Orbit Local Signing (identity.sh).
# A certificate macOS can't trace to Apple's root is no use, which happens when Xcode leaves out Apple's
# intermediate certificate that signed it: then this adds that certificate (`intermediate`) to the login keychain,
# unless one with its SHA-1 hash is in the keychains already, and looks again.
development_identity() {
  local found=$(apple_development -v)
  if [[ -z $found && -n $(apple_development) ]]; then
    local sha1=${(U)${=$(shasum -a 1 $intermediate)}[1]}           # the file is the certificate itself (DER)
    if [[ $(security find-certificate -a -Z 2>/dev/null) != *"SHA-1 hash: $sha1"* ]]; then
      security add-certificates $intermediate 2>/dev/null
      found=$(apple_development -v)
    fi
  fi
  [[ -n $found ]] && print -r -- $found
}
apple_development() {
  security find-identity $@ -p codesigning 2>/dev/null \
    | awk -F'"' '$2 ~ /^Apple Development: / { split($1, field, " "); print field[2], $2 }' | sort | head -n 1
}

# Siri support (Sources/Intents.swift) needs metadata that only Xcode's tools extract; the Command Line Tools
# can't. It also needs an Apple Development certificate (`development_identity`). This finds an Xcode that can: the
# selected developer folder, else Xcode in /Applications. Returns 0 when there is the certificate too, 1 without
# Xcode, 2 while its licence is not accepted, which makes its tools refuse to run, 3 when this version of Xcode has
# already failed at it (build.sh), and 4 without the certificate. Prints the folder of the Xcode it found.
# It also writes the answer to $verdict: the status and the folder, then the files whose change can change the
# answer, the keychains among them, so Orbit knows when to ask again without running Xcode's tools.
xcode() {
  local dir found= rc=1 inputs=(/var/db/xcode_select_link /Library/Preferences/com.apple.dt.Xcode.plist)
  for dir in "${DEVELOPER_DIR:-$(xcode-select -p 2>/dev/null)}" /Applications/Xcode.app/Contents/Developer; do
    [[ -n $dir ]] && inputs+=($dir:h/Info.plist)                 # replaced when Xcode is installed or updated
    [[ -n $dir && -x $dir/usr/bin/xcodebuild ]] || continue       # the Command Line Tools have none
    if ! $dir/usr/bin/xcodebuild -license check >/dev/null 2>&1; then rc=2
    elif ! DEVELOPER_DIR=$dir xcrun --find appintentsmetadataprocessor >/dev/null 2>&1; then continue
    elif [[ -f $unsupported && $(<$unsupported) == $($dir/usr/bin/xcodebuild -version 2>/dev/null) ]]; then rc=3
    else
      inputs+=(${(f)"$(keychains)"})                             # where Xcode puts a new certificate
      development_identity >/dev/null && rc=0 || rc=4
    fi
    found=$dir
    break
  done
  mkdir -p $verdict:h
  print -rl -- "$rc $found" $inputs > $verdict.$$ && mv -f $verdict.$$ $verdict
  [[ -n $found ]] && print -r -- $found
  return $rc
}

# `make install` at a terminal on a Mac without Xcode: says what Xcode would add and offers its App Store page,
# once. Siri support is not a setting: Orbit adds it like an update once Xcode is ready, and macOS turns an app's
# access off, in System Settings.
offer_xcode() {
  [[ -t 0 && -t 1 ]] || return 0
  local state=0
  xcode >/dev/null || state=$?
  if (( state == 2 )) && [[ $(installed) != *" intents" ]]; then
    print "  Siri & Shortcuts support waits for Xcode's licence: open Xcode once and accept the licence, then Orbit adds this support."
  elif (( state == 4 )) && [[ $(installed) != *" intents" ]]; then
    print "  Siri & Shortcuts support needs an Apple Development certificate: Orbit's Settings shows how to create one for free."
  elif (( state == 1 )) && [[ ! -f $offered ]]; then
    print "  Siri & Shortcuts support lets Siri, Apple Intelligence, Shortcuts and Spotlight start, stop and check your orbits."
    print "  Orbit adds this support once Xcode is installed (free, about 10 GB from the App Store)."
    mkdir -p $offered:h
    : > $offered
    read -q "?  Open Xcode in the App Store now? [y/N] "
    local answer=$?
    print
    (( answer )) || open $xcode_store
  fi
}

# Exits unless no orbit runs, like the app, which never interrupts an orbit for an update.
require_idle() {
  local record pid running=()
  for record in $runtime/*.pid(N); do
    read -r pid _ < $record                     # a record is "<pid> <start time>"
    kill -0 $pid 2>/dev/null && running+=(${record:t:r})
  done
  (( $#running )) || return 0
  print -u2 "  ${(j:, :)running} still running: stop every orbit, then run this again (nothing changed)"
  exit 1
}

# Waits up to 5 s for process <pid> (the agent) to exit.
await_exit() {
  zmodload zsh/zselect                                            # a 50 ms wait without starting a process
  for _ in {1..100}; do kill -0 $1 2>/dev/null || break; zselect -t 5 || true; done
}

# Quits a running agent. Call require_idle first, so it has no orbits to stop.
stop_agent() {
  if pkill -TERM -x -U $UID Orbit 2>/dev/null; then
    for _ in {1..50}; do pgrep -x -U $UID Orbit >/dev/null || break; sleep 0.1; done
  fi
}

# The build number of <Orbit.app>, 0 when it has none.
build_of() { plutil -extract CFBundleVersion raw $1/Contents/Info.plist 2>/dev/null || print 0 }

# The channel <Orbit.app> was installed from: "release" for a release build (scripts/dmg.sh), downloaded and updated
# from GitHub releases, or "source" for one built from a clone and updated from it. build.sh records it in
# Info.plist (OrbitChannel), and each update keeps it, as it is built or downloaded the same way. A release from
# before that key is told by its OrbitRelease.
channel_of() {
  local plist=$1/Contents/Info.plist channel
  channel=$(plutil -extract OrbitChannel raw $plist 2>/dev/null) \
    || { plutil -extract OrbitRelease raw $plist >/dev/null 2>&1 && channel=release || channel=source }
  print -r -- $channel
}

# Exits, having said how to switch, when an installed Orbit is a release, unless SWITCH=1: building from source
# replaces a release only when asked to, as each channel has its own updates.
refuse_switch() {
  [[ ${SWITCH-} == 1 ]] && return 0
  local copy
  for copy in ${(f)"$(orbits)"}; do
    [[ $(channel_of $copy) == release ]] || continue
    print -u2 "  Orbit is installed from a release at ${copy/#$HOME/~}, which updates from GitHub: nothing changed."
    print -u2 "  To switch this Mac to Orbit built from source, run: make install SWITCH=1"
    exit 1
  done
}

# Whether <path> is an Orbit.app, not a launcher.
orbit_app() {
  [[ -d $1 && $(plutil -extract CFBundleIdentifier raw $1/Contents/Info.plist 2>/dev/null) == $identifier ]] \
    && ! plutil -extract OrbitTask raw $1/Contents/Info.plist >/dev/null 2>&1
}

# Every installed Orbit.app, one path per line, where it belongs first: in an Applications folder, or beside the
# launchers. A disk image, the Trash, the stage or another folder holds no installed Orbit.
orbits() {
  local candidate
  for candidate in $app $^applications/Orbit.app $former; do
    if orbit_app $candidate; then print -r -- ${candidate:A}; fi
  done | awk '!seen[$0]++'
}

# The installed Orbit.app: the one where it belongs, else the one found first (`orbits`), else where it goes.
installed_app() { local found=(${(f)"$(orbits)"}); print -r -- ${found[1]:-$app} }

# Every installed Orbit.app but <keep>, one path per line.
copies() { orbits | grep -vxF -- ${1:A} || true }

# Forgets <Orbit.app> in Launch Services and moves it to the Trash, under a name of its own there.
retire() {
  local trash=~/.Trash/${1:t:r}
  [[ -e $trash.app ]] && trash+=" $(date +%H.%M.%S)"
  mkdir -p ~/.Trash
  $lsregister -u $1 2>/dev/null || true
  mv $1 $trash.app && print "  moved     ${1/#$HOME/~} to the Trash"
}

# Whether the orbit command is Orbit's link, wherever it points now.
linked() { [[ -L $command && $(readlink $command) == */Orbit.app/Contents/MacOS/Orbit ]] }

# Links the orbit command to <Orbit.app>, unless something else has that name.
link_command() {
  if linked || [[ ! -e $command && ! -L $command ]]; then
    mkdir -p $command:h
    ln -sfn $1/Contents/MacOS/Orbit $command
  fi
}

# Puts <Orbit.app> in place of the installed one at $app (two renames) and registers it, then has it sync the
# launchers and links the orbit command to it, unless something else has that name. Never over a release unless
# SWITCH=1 (`refuse_switch`).
place() {
  [[ -x $1/Contents/MacOS/Orbit ]] || { print -u2 "  no complete Orbit.app at $1: nothing installed"; exit 1 }
  [[ -n $app ]] || { print -u2 "  $(unwritable): nothing installed"; exit 1 }
  refuse_switch
  mkdir -p $app:h
  rm -rf $app.old
  [[ -d $app ]] && mv $app $app.old
  mv $1 $app
  rm -rf $app.old
  $lsregister -f $app                                     # before the sync, which tells Siri of the orbits
  $app/Contents/MacOS/Orbit internal sync || true
  link_command $app
  rm -rf $stage/Orbit.app $stage/commit
  print "  installed Orbit $(plutil -extract CFBundleShortVersionString raw $app/Contents/Info.plist) in ${app/#$HOME/~}"
  [[ $app == $applications[1]/* ]] || print "  $(unwritable), so Orbit is in ${${app:h}/#$HOME/~} instead"
}

# Why Orbit is not in /Applications, and what to do about it.
unwritable() {
  local user=${USER:-$(id -un)}
  print -r -- "$applications[1] is not writable by $user: ask an administrator to make $user one in System Settings ›" \
    "Users & Groups, or to give $user write access to $applications[1]"
}

# Moves <Orbit.app>, installed where it does not belong (beside the launchers, or in ~/Applications while
# /Applications is writable), to $app once process <pid> (the agent, which asks for this at launch) has exited,
# then hands it each <url>. When $app holds an Orbit already, the newer of the two stays, the one in $app when they
# are the same build, and the other goes to the Trash. Settings, orbits and the pinned keys stay where they are.
relocate() {
  local pid=$1 from=${2:A} kept
  shift 2
  await_exit $pid
  lock
  if [[ -z $app || ${from:A} == ${app:A} ]]; then
    kept=$from
  elif orbit_app $app && (( $(build_of $app) >= $(build_of $from) )); then
    kept=$app
    retire $from
  else
    orbit_app $app && retire $app
    $lsregister -u $from 2>/dev/null || true
    mkdir -p $app:h
    if mv $from $app; then
      kept=$app
      print "  moved     Orbit from ${${from:h}/#$HOME/~} to ${${app:h}/#$HOME/~}"
    else
      kept=$from
      print "  could not move Orbit from ${${from:h}/#$HOME/~} to ${${app:h}/#$HOME/~}, so it stays"
    fi
  fi
  $lsregister -f $kept
  $kept/Contents/MacOS/Orbit internal sync || true            # launchers that start the Orbit kept
  link_command $kept
  for url in $@; do open -g -a $kept $url; done
}
