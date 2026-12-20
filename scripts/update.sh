#!/bin/zsh
# Orbit's updates. The install is this git clone; an update brings it up to its upstream and rebuilds.
#
#   update.sh            `make update`: prepare, then install right away. Only when no orbit runs.
#   update.sh check      fetch and compare; exits 10 when a newer version than the installed Orbit exists, 3 offline
#   update.sh prepare [--installed]
#                        fetch, and when the upstream (or this clone) is ahead of the installed Orbit, build that
#                        commit into the stage. Nothing installed changes. The agent runs this every 2 h. Exits 3
#                        when offline. With --installed, build the installed commit instead, without fetching.
#   update.sh install [--after <pid>] [--installed] [<url>…]
#                        wait for <pid> (the agent) to exit, prepare again unless the stage was readied in the last
#                        10 minutes with all it can have (always with --installed), fast-forward the clone, put the
#                        new Orbit.app in place, then hand it each <url> (the requests the old one was started with,
#                        or its windows).
#
# Siri support comes like an update: once this Mac has Xcode and an Apple Development certificate (`xcode` in
# lib.sh), every build has it, so when it is all that is new, prepare builds the installed commit with it, and
# one install brings both. It is no new version, so `check` ignores it. Outside Automatically mode the agent adds
# it with --installed, which never brings in a newer commit. A build is named by its commit, then " intents" when
# it has Siri support (`identity` in lib.sh).
#
# Only signed commits come in: the clone moves to the upstream only by a fast-forward whose every new commit is
# signed by a key pinned at install (`trusted`). Otherwise it says why in Orbit.log and in $stage/refused, which
# Settings shows, and builds nothing new.
#
# Never moves the clone backwards or across local commits, and never prompts, since there is no terminal.
set -euo pipefail
cd "${0:A:h}/.."
source scripts/lib.sh
git rev-parse --git-dir >/dev/null 2>&1 || { print "  not a git clone, so there is nothing to update from"; exit 0 }
export GIT_TERMINAL_PROMPT=0 GIT_SSH_COMMAND="ssh -o BatchMode=yes -o ConnectTimeout=15"

# Sets `target` to the build to install and `current` when the installed Orbit (`have`) is that already. The
# commit is the upstream's after a fetch when the clone may move to it (`trusted`), else this clone's, or with
# --installed the installed one.
# Siri support is in it when this Mac can add it, and in the installed commit when it has it already.
latest() {
  mkdir -p $stage
  have=$(installed)
  if [[ ${1-} == --installed && -n $have ]]; then
    target=${have% intents}
  else
    touch $stage/checked
    rm -f $stage/refused
    git fetch --quiet --no-tags 2>/dev/null || { offline=1; print "  could not fetch, so using the commits already here" }
    local upstream
    target=$(git rev-parse --short=12 HEAD)
    if upstream=$(git rev-parse '@{upstream}' 2>/dev/null) \
       && ! git merge-base --is-ancestor $upstream HEAD && trusted $upstream; then   # else local commits: build those
      target=${upstream:0:12}
    fi
  fi
  if [[ $have == "$target intents" ]] || xcode >/dev/null; then target+=" intents"; fi
  current=false
  [[ $have == $target ]] && current=true
  true
}

# The full hash of the one commit whose hash starts with <hash>, or nothing. What an update builds, checks and merges is
# always named this way: git takes a short hash for a tag or branch of that name first, which anyone who can push could
# make, and a full hash only ever for the commit.
commit_of() {
  local found=(${(f)"$(git rev-parse --disambiguate=$1 2>/dev/null)"})
  found=(${(f)"$(print -l $found | git cat-file --batch-check='%(objecttype) %(objectname)' | sed -n 's/^commit //p')"})
  (( $#found == 1 )) && print $found
}

# Whether the clone may fast-forward to <commit>: <commit> follows HEAD, and every commit from HEAD to it is signed
# by a key in $signers. Git checks each signature itself, with this file and macOS's ssh-keygen named here, so no
# setting of the clone's counts, and only a good signature by a listed key ("G") passes. Otherwise says why, in
# Orbit.log with the commit, and in $stage/refused for Settings.
trusted() {
  local commit why=
  local verify=(git -c gpg.format=ssh -c gpg.ssh.allowedSignersFile=$signers -c gpg.ssh.program=/usr/bin/ssh-keygen
    -c gpg.program=/usr/bin/false -c gpg.x509.program=/usr/bin/false)
  if [[ ! -s $signers ]]; then
    why="no trusted keys are pinned on this Mac. Run make install in Orbit's folder."
  elif ! git merge-base --is-ancestor HEAD $1 2>/dev/null; then
    why="its history does not follow this one (not a fast-forward)."
  else
    for commit in ${(f)"$(git rev-list HEAD..$1)"}; do
      if ! $verify verify-commit $commit >/dev/null 2>&1 \
         || [[ $($verify log -1 --format='%G?' $commit 2>/dev/null) != G ]]; then
        why="not signed by a trusted key."
        break
      fi
    done
  fi
  [[ -z $why ]] && return 0
  print -r -- "Update not installed: $why" > $stage/refused
  print -r -- "  Update not installed: $why (${commit:-$1})"
  return 1
}

# Reports whether a newer version than the installed Orbit exists. Fetches and compares only.
check() {
  local target current have
  latest
  if [[ ${target% intents} == ${have% intents} ]]; then print "  up to date ($have)"; return 0; fi
  print "  available $target"
  return 10
}

prepare() {
  local target current have
  latest ${1-}
  rm -rf $stage/src                                               # left by a build that failed or was interrupted

  if $current; then
    rm -rf $stage/Orbit.app $stage/commit
    print "  up to date ($(installed))"
    return
  fi
  if [[ -d $stage/Orbit.app && $(cat $stage/commit 2>/dev/null) == $target ]]; then
    touch $stage/commit                                           # confirmed the latest just now
    print "  ready     $target"
    return
  fi

  print "  building  $target"
  rm -rf $stage/Orbit.app $stage/commit
  git worktree prune                                              # forget one that was deleted, by an uninstall too
  git worktree add --quiet --detach $stage/src $(commit_of ${target% intents})
  if ! (repo=$PWD; cd $stage/src && ORBIT_SOURCE=$repo scripts/build.sh >/dev/null); then
    git worktree remove --force $stage/src
    print "  could not build $target"
    return 1
  fi
  mv $stage/src/build/Orbit.app $stage/Orbit.app
  $lsregister -u $stage/Orbit.app 2>/dev/null || true             # not a candidate for orbit:// links
  git worktree remove --force $stage/src
  identity $stage/Orbit.app > $stage/commit
  # A build of the installed commit with no more Siri support than the installed Orbit is discarded: no news
  # when Xcode failed at Siri support, a loss when build.sh fell back to Orbit Local Signing, as after the Apple
  # Development certificate expired. The agent applies the same rule (`staged` in Sources/Updater.swift).
  if [[ $(<$stage/commit) == $have || "$(<$stage/commit) intents" == $have ]]; then
    print "  kept      $have (the build is $(<$stage/commit))"
    rm -rf $stage/Orbit.app $stage/commit
    return
  fi
  print "  ready     $(<$stage/commit)"
}

install() {
  if [[ ${1-} == --after ]]; then
    await_exit $2
    shift 2
  fi
  local installed=
  [[ ${1-} == --installed ]] && { installed=$1; shift }
  # Install the latest commit, or what is staged when offline. A stage that a prepare built or confirmed in the
  # last 10 minutes counts as the latest, unlike one that a later `check` merely fetched past, unless it lacks
  # Siri support that Xcode can now add. --installed always prepares again, which confirms the stage.
  offline=0
  local fresh=($stage/commit(Nmm-10))
  if [[ -n $installed || ! -d $stage/Orbit.app || -z $fresh ]] \
     || { [[ $(<$stage/commit) != *" intents" ]] && xcode >/dev/null }; then
    prepare $installed || true
  fi
  if [[ -d $stage/Orbit.app ]]; then
    local target=$(<$stage/commit)
    # Checked again, whatever prepare found: the clone moves only to a trusted commit.
    local commit=$(commit_of ${target% intents})
    if [[ -n $commit ]] && { git merge-base --is-ancestor $commit HEAD 2>/dev/null || trusted $commit } \
       && git merge --ff-only --quiet $commit 2>/dev/null; then
      place $stage/Orbit.app
    else
      print "  could not fast-forward to $target, so kept $(installed)"
      rm -rf $stage/Orbit.app $stage/commit                       # else every launch would try it again
    fi
  fi
  for url in $@; do open -g -a $app $url; done
}

case ${1-} in
  prepare) lock; offline=0; prepare ${2-}; exit $(( offline ? 3 : 0 )) ;;     # 3: could not reach the remote
  check) lock; offline=0; check && rc=0 || rc=$?; (( offline )) && exit 3; exit $rc ;;   # 10: one is available
  install) shift; lock; install $@ ;;
  "")
    require_idle
    lock
    prepare
    [[ -d $stage/Orbit.app ]] || exit 0
    stop_agent
    install
    ;;
  *) print -u2 "usage: update.sh [check | prepare [--installed] | install [--after <pid>] [--installed] [<url>…]]"
     exit 64 ;;
esac
