# Security

## Reporting a vulnerability

Please report a vulnerability privately through
[GitHub's security advisories](https://github.com/tbgihu/orbit/security/advisories/new), not in a public issue.
Include what you found, how to reproduce it, and the commit you tested.

## Supported versions

Only the newest commit on `main`, which Orbit updates itself to.

## What Orbit runs

Orbit runs the commands in your `orbits.json` with your user's rights, by zsh, with the same environment as your
terminal. Treat an orbit entry someone sends you like any shell command: read it before you add it.

## What Orbit keeps

- **Your orbits**, in `~/.config/orbit/orbits.json`, which Orbit rewrites only for an add, edit, rename or delete,
  and only the entry that changes.
- **Each orbit's output**, in `~/Library/Logs/Orbit`, at most 10 MB per orbit.
- **The app and its Spotlight launchers**, in `~/Applications/Orbit`, and the `orbit` command, a link in
  `~/.local/bin`.
- **Its signing certificate**, when you have no Apple Development certificate: created at install for this Mac only,
  in a keychain of its own in `~/Library/Application Support/Orbit/signing`, outside your login keychain and search
  list. Its password is in the same folder and unlocks only that keychain.
- **The keys it trusts for updates**, in `~/Library/Application Support/Orbit/allowed_signers`: those of
  `scripts/allowed_signers` when you installed Orbit.
- **Its socket and process records**, in your private temporary folder. The socket is yours alone (mode 600), and
  Orbit answers only a process of the same user.

`make uninstall` lists all of it, asks, and removes it.

## Where Orbit connects

Nowhere of its own, except to update: `git fetch` from the repository you cloned, every 2 hours unless updates are
set to Manually, and when you click **Check for Updates**. To show where a service answers, it checks the addresses
of your own orbits, on this Mac or where their `url` points. It sends nothing about this Mac or your orbits.

## How updates are checked

Orbit fast-forwards the clone you installed it from only when every new commit carries a good SSH signature by a key
it trusts, checked with `git verify-commit` against the keys it keeps, never against a file or setting that came
with the update. History that does not follow the clone's is refused too. Anything else is refused, with a line such
as *Update not installed: not signed by a trusted key* in **Settings** and in `~/Library/Logs/Orbit/Orbit.log`, and
the Orbit you have keeps running. No update changes the keys Orbit trusts. The release key signs commits; an offline
recovery key, trusted the same way, signs if the release key is ever lost. A new key reaches your Mac when you run
`make install` again.
