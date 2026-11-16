# Changelog

All notable changes to Orbit are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and Orbit uses [Semantic Versioning](https://semver.org/).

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
- Siri, Apple Intelligence and Shortcuts support, with Xcode and a free Apple Development certificate.
- Signed updates from the clone, automatically, download only or manually, never while an orbit runs. Orbit
  fast-forwards its clone only to commits signed by a key it trusts; anything else is refused, and Settings says why.
- Export Configuration, and `make uninstall` or Uninstall Orbit in Settings, which removes Orbit and everything it
  stored after listing it all.
