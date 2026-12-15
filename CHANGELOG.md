# Changelog

All notable changes to Orbit are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and Orbit uses [Semantic Versioning](https://semver.org/).

## Unreleased

### Changed

- Orbit lives in one place, `/Applications/Orbit.app`, downloaded or built from source; `make install` puts it
  there, and an Orbit installed in `~/Applications/Orbit` moves there the next time it opens or is installed, with
  its launchers and the `orbit` command. A user who can't write to `/Applications` gets it in `~/Applications`, and
  is told what to ask an administrator for. The Spotlight launchers stay in `~/Applications/Orbit`.
- Settings says where updates come from: signed releases on GitHub, or signed commits of the clone. Each kind
  prepares its updates in a folder of its own.
- Orbit records the channel it was installed from, the release or a build from source, and every update keeps it.
  Settings shows it, as *Installed from a release on GitHub* or *Installed from a source build in* the clone.
- Switching channels takes a choice of yours. Where the release is installed, `make install` changes nothing and
  says to run `make install SWITCH=1`. Opened where Orbit built from source is installed, the release asks once:
  **Switch to Release** replaces the build from source, and **Keep Source Build** quits it and moves it to the Trash,
  or leaves it on its disk image. Either way one Orbit stays, with its launchers, the `orbit` command, your orbits
  and settings ([One Orbit, in Applications](https://github.com/tbgihu/orbit#one-orbit-in-applications)).

### Fixed

- A downloaded Orbit creates its Spotlight launchers in `~/Applications/Orbit`, as Orbit built from source does,
  and each launcher starts the Orbit that made it.
- Opened from its disk image or the Downloads folder, Orbit offers to move itself to Applications, checks the
  copy's signature, and links the `orbit` command and pins its update keys only once it is there.
- One Orbit at a time. When two copies of one channel are installed, the newer one stays, the one in
  `/Applications` when both are the same build, and the other goes to the Trash, with a note saying so.
  `make install` never installs an older build than one installed unless run as `ORBIT_DOWNGRADE=1 make install`.

## 1.0.0 - 2026-11-16

### Added

- Orbits: commands or scripts you run often, each started and stopped from Spotlight by its name, through a launcher
  Orbit creates by itself.
- A badge in the menu bar for each running orbit, with its state: starting, running, a task's progress as a filling
  ring, one ring section per step of a chain, and `!` on a failed run. Its menu lists every orbit and where each
  service answers.
- A window to add, start, stop, reorder, edit and delete orbits, and `orbits.json` to edit them by hand, described by
  a schema.
- Where a service answers, found from the ports its processes listen on, and its web page opened when ready.
- The `orbit` command, with JSON output, for you, your scripts and AI agents.
- Siri, Apple Intelligence and Shortcuts support for Orbit built from source, with Xcode and a free Apple
  Development certificate.
- A disk image to download from GitHub releases: drag Orbit to Applications, allow it once in Privacy & Security,
  and it updates itself from later releases. Orbit can also be built from source with `make install`.
- Signed updates, automatically, download only or manually, never while an orbit runs. A downloaded Orbit installs
  only a newer release whose checksums carry a good SSH signature by a key it trusts, and Orbit built from source
  fast-forwards its clone only to commits signed by one. Anything else is refused, and Settings says why.
- `make dmg`, which makes a release's disk image, `SHA256SUMS` and its SSH signature. The same commit always builds
  the same Orbit.app.
- Export Configuration, and `make uninstall` or Uninstall Orbit in Settings, which removes Orbit and everything it
  stored after listing it all.
