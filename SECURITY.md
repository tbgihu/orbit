# Security

## Reporting a vulnerability

Please report a vulnerability privately through
[GitHub's security advisories](https://github.com/tbgihu/orbit/security/advisories/new), not in a public issue.
Include what you found, how to reproduce it, and the commit you tested.

## Supported versions

Only the newest release and the newest commit on `main`, which Orbit updates itself to.

## What Orbit runs

Orbit runs the commands in your `orbits.json` with your user's rights, by zsh, with the same environment as your
terminal. Treat an orbit entry someone sends you like any shell command: read it before you add it.

## What Orbit keeps

- **Your orbits**, in `~/.config/orbit/orbits.json`, which Orbit rewrites only for an add, edit, rename or delete,
  and only the entry that changes.
- **Each orbit's output**, in `~/Library/Logs/Orbit`, at most 10 MB per orbit.
- **The app and its Spotlight launchers**: Orbit in `/Applications` (`~/Applications` for a user who can't write
  to `/Applications`), downloaded or built from source, the launchers in `~/Applications/Orbit`, and the `orbit`
  command, a link in `~/.local/bin`.
- **The keys it trusts for updates**, in `~/Library/Application Support/Orbit/allowed_signers`: those of
  `scripts/allowed_signers` when you installed Orbit.
- **Its signing certificate**, when you have no Apple Development certificate: created at install for this Mac only,
  in a keychain of its own in `~/Library/Application Support/Orbit/signing`, outside your login keychain and search
  list. Its password is in the same folder and unlocks only that keychain.
- **Its socket and process records**, in your private temporary folder. The socket is yours alone (mode 600), and
  Orbit answers only a process of the same user.

`make uninstall` lists all of it, asks, and removes it.

## Where Orbit connects

Nowhere of its own, except to update, every 2 hours unless updates are set to Manually, and when you click **Check
for Updates**: `git fetch` from the repository you cloned, or for a downloaded Orbit the latest release's files from
`github.com/tbgihu/orbit/releases`. To show where a service answers, it checks the addresses
of your own orbits, on this Mac or where their `url` points. It sends nothing about this Mac or your orbits.

## How updates are checked

Orbit installs only what a key it trusts has signed, and checks each signature with git or `ssh-keygen` against the
keys it keeps, never against a file or setting that came with the update:

- **Built from source**: the clone moves only by a fast-forward, and only when every new commit carries a good SSH
  signature by one of the keys (`git verify-commit`). History that does not follow the clone's is refused too.
- **Downloaded**: a release's `SHA256SUMS` must carry a good SSH signature by one of the keys, for files
  (`ssh-keygen -Y verify -n file`), and the disk image must match its checksum and hold a validly signed Orbit.app
  newer than the one you have.

Anything else is refused, with a line such as *Update not installed: not signed by a trusted key* in **Settings** and in
`~/Library/Logs/Orbit/Orbit.log`, and the Orbit you have keeps running. No update changes the keys Orbit trusts. The
release key signs releases and commits; an offline recovery key, trusted the same way, signs if the release key is
ever lost. A new key reaches your Mac when you
install Orbit again, from a download you have verified or from source.

A downloaded Orbit is signed ad hoc, with the hardened runtime, so no signing key is kept on any Mac that builds it,
and the same commit always builds the same Orbit.app. macOS asks you to allow it once, in **Privacy & Security**.
