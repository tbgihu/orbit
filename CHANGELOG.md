# Changelog

All notable changes to Orbit are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and Orbit uses [Semantic Versioning](https://semver.org/).

## 0.1.0 - 2026-12-20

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
- One place for Orbit, `/Applications/Orbit.app`, for the disk image and `make install` alike (in `~/Applications` only
  where an account can't write to `/Applications`), where no copy is replaced with an older one unasked. Opened from the
  disk image or Downloads, Orbit offers to move itself there. One copy is kept, and its Spotlight launchers stay in
  `~/Applications/Orbit`.
- One kind installed at a time, the release or a build from source, recorded with the app and shown in Settings as
  **Installed from**. `make install` replaces a release only with `make install SWITCH=1`, and a release opened over a
  build from source asks once, **Switch to Release** or **Keep Source Build**
  ([One Orbit, in Applications](https://github.com/tbgihu/orbit#one-orbit-in-applications)).
- `make dmg`, which makes a release's disk image, `SHA256SUMS` and its SSH signature. The same commit always builds
  the same Orbit.app.
- Export Configuration, and `make uninstall` or Uninstall Orbit in Settings, which removes Orbit and everything it
  stored after listing it all.
