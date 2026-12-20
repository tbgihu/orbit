# Orbit design

How Orbit runs your background tasks and never leaves one behind. The [README](README.md) is the guide to using it;
[SECURITY.md](SECURITY.md) lists what it reads, keeps and trusts.

## One binary, three roles

- **The agent**, `Orbit.app`: it runs the orbits and shows the menu bar, the window and Settings.
- **A launcher** per orbit, in `~/Applications/Orbit`: a copy of the binary that names its orbit, asks the agent to
  start or stop it, and exits. Launchers are apps because Spotlight ranks apps first.
- **The `orbit` command**, which Siri and Shortcuts share their actions with.

Only the agent decides. Everything else asks it over a socket in your temporary folder and reads back one snapshot, which
is also what `orbit list --json` prints, so no two places can disagree.

## The config

`~/.config/orbit/orbits.json` is the only record of what an orbit is, and you can edit it by hand at any time. A change
made in Orbit rewrites the one entry it is about, leaves the rest as you wrote it, and checks the whole result before it
is saved. An orbit's `id` is what its log, launcher and history go by, so renaming it keeps them.

## Starting a run

Each run has a process group of its own and writes its output to a log.

- **Environment.** Orbit asks your shell for what it exports in a terminal, once at launch and again when a startup file
  changed, so a command finds the same programs. If the shell doesn't answer, orbits run with Orbit's own environment and
  a login shell.
- **Unattended.** Where your command and environment leave it open, Orbit adds the settings that keep a run from waiting
  for input, and those that make progress visible. A line that uses more shell than Orbit can read with certainty runs
  exactly as written.
- **Progress** is read from the output by one reader per tool. A line that doesn't match is ignored: no figure is better
  than a wrong one.

## Stopping, and nothing left behind

Stop sends SIGTERM to the whole group and, after a grace period, SIGKILL to what is left. A watchdog process does the same
if Orbit itself is force quit. Records of the running groups, in the same temporary folder, let the next Orbit clean up
after a crash.

## Installing and updating

One Orbit per Mac, in one place. An install swaps the app with two renames, one installer runs at a time, and none runs
while an orbit does. A copy from the disk image installs a newer release whose `SHA256SUMS` is signed by a pinned key; one
built from source installs commits signed by such a key. A prepared update is tried once by itself: if Orbit is still the
old version afterwards, it waits for you to click.
