# Orbit

Start background tasks from Spotlight and see them in the menu bar. Native macOS, no dependencies.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/hero-dark.png">
  <img src="docs/hero-light.png" width="880" alt="Spotlight with web preview typed and its launcher selected. Beside it, Orbit's badges in the menu bar and its open menu: web preview running on localhost:8080 with Open in Browser and Copy Hostname, then photo sync running with its ring filling, then storybook starting.">
</picture>

An orbit is a command or script you run often: a local web server, an SSH tunnel, a sync. Type its name in
Spotlight to start it, again to stop it. The menu bar shows what is running, how far a task has got, and where a
service answers.

## Requirements

macOS 15 or later.

## Install

1. **Download** `Orbit-<version>-<build>.dmg` from the [latest release](https://github.com/tbgihu/orbit/releases/latest).
2. **Drag Orbit to Applications.** Open the downloaded file: a window shows Orbit beside your Applications folder.
   Drag Orbit onto Applications, then eject the disk image (the eject button next to "Orbit" in Finder's sidebar).
3. **Try to open Orbit once.** Double-click Orbit in Applications. macOS says *"Orbit" Not Opened* and that Apple
   could not verify it is free of malware. This is expected: Orbit is signed on its own, not by Apple. Click
   **Done**, not Move to Trash.
4. **Allow it.** Open **System Settings › Privacy & Security** and scroll down to **Security**. Next to *"Orbit" was
   blocked to protect your Mac*, click **Open Anyway**, then enter your password or use Touch ID. In the dialog that
   follows, click **Open Anyway** again. macOS remembers this, so you do it once, not at every update.
5. **Approve what macOS asks later.** Orbit asks for nothing at launch. When an orbit of yours reads a protected
   folder, such as Documents or Desktop, macOS asks once whether Orbit may: click **Allow**. You can change these in
   **System Settings › Privacy & Security** at any time.
6. **Use the `orbit` command (optional).** Orbit links it into `~/.local/bin` the first time it opens. If your shell
   does not find it, add that folder to your `PATH`:
   `echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.zprofile`, then open a new terminal window.

Orbit is in your menu bar while an orbit runs, and in Spotlight as **Orbit**. Its window opens when you open it.
Its Spotlight launchers go in a folder of their own, `~/Applications/Orbit`. Opened from the disk image or the
Downloads folder, Orbit offers to move itself to Applications, where it keeps its launchers, the `orbit` command and
its updates.

### One Orbit, in Applications

Orbit lives in one place, `/Applications/Orbit.app`, whether downloaded or built from source. An administrator can
put it there without `sudo`. For a user who can't write to `/Applications`, Orbit goes in `~/Applications` instead
and says so, with what to ask an administrator for. An Orbit installed anywhere else moves to Applications the next
time it opens or is installed, and takes its launchers and the `orbit` command along.

A downloaded Orbit and Orbit built from source are the same app to macOS: they share your orbits, settings,
launchers and the `orbit` command, so one is installed at a time. Each is a channel, with updates of its own, and
Orbit records which one it was installed from. **Settings** shows it: *Installed from a release on GitHub*, or
*Installed from a source build in* the clone's folder.

Switching channels takes a choice of yours:

- **To Orbit built from source:** where a downloaded Orbit is installed, `make install` changes nothing and says so.
  Run `make install SWITCH=1` to replace it.
- **To the release:** opened where Orbit built from source is installed, a downloaded Orbit asks once. **Switch to
  Release** puts it in Applications in place of the build from source. **Keep Source Build** quits it and moves it
  to the Trash, or leaves it on its disk image, and opens the build from source.

Either switch moves the other copy to the Trash, links the launchers and the `orbit` command to the Orbit kept, and
keeps your orbits, settings and the keys Orbit trusts for updates. Only one Orbit runs at a time: while one runs,
opening the other opens the one running, so quit it from its menu first.

Within a channel, when two copies are installed, the newer one stays, the one in `/Applications` when both are the
same build, and the other goes to the Trash. `make install` never installs an older build than one installed unless
you run `ORBIT_DOWNGRADE=1 make install`.

### Verify the download (optional)

Each release has `SHA256SUMS`, the disk image's checksum, and `SHA256SUMS.sig`, its SSH signature by one of the keys
in [`scripts/allowed_signers`](scripts/allowed_signers). Download both and that file into the folder that holds the
disk image, then run:

```sh
shasum -a 256 -c SHA256SUMS
ssh-keygen -Y verify -f allowed_signers -n file -s SHA256SUMS.sig \
  -I "$(ssh-keygen -Y find-principals -f allowed_signers -s SHA256SUMS.sig)" < SHA256SUMS
```

The first says `OK` for the disk image, the second `Good "file" signature`. Anything else: do not open it.

### Build from source

With the Xcode Command Line Tools (`xcode-select --install`):

```sh
git clone https://github.com/tbgihu/orbit && cd orbit && make install
```

This builds Orbit from source, signs it with your Apple Development certificate if you have one, else with a
certificate created for this Mac only, and installs it to `/Applications`, with the `orbit` command in
`~/.local/bin`. Keep the folder you cloned: Orbit updates from it. Siri and Shortcuts support comes with this
install only. Where a downloaded Orbit is installed, run `make install SWITCH=1` instead to replace it
([One Orbit, in Applications](https://github.com/tbgihu/orbit#one-orbit-in-applications)).

`make dmg` makes the files of a release of the current commit in `build/release`: the disk image, `SHA256SUMS` and
its signature with your git signing key (`user.signingkey`), which must be one of `scripts/allowed_signers`. The
same commit always builds the same Orbit.app, so anyone can rebuild a release and compare.

## Use

- Open **Orbit** and click **+** to add an orbit. Click one to start or stop it, drag to reorder, and right-click
  to edit or delete.
- Open Spotlight (`⌘ Space`, the Spotlight key, or the magnifying glass in the menu bar), type an orbit's name and
  press `↩` to start it. Do the same again to stop it.
- The menu bar shows a badge for each running orbit, with `!` on a failed one. Its menu lists every orbit, with
  the running and failed ones expanded, and opens Orbit.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/window-dark.png">
  <img src="docs/window-light.png" width="500" alt="The Orbit window listing five orbits: web preview running on localhost:8080, photo sync running with its ring filling, storybook starting, db tunnel failed with exit 255 and marked with an exclamation mark, and keep awake stopped.">
</picture>

Each badge shows its orbit's state:

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/badges-dark.png">
  <img src="docs/badges-light.png" width="520" alt="Menu bar badges in each state: starting, dimmed with its satellite turning; running; progress, its ring filling; chain, one ring section per step; failed, marked with an exclamation mark.">
</picture>

To share an orbit, send its entry from the configuration file. Orbit creates the Spotlight launcher by itself.

## Works with AI agents, Siri and Shortcuts

The `orbit` command does what the app does, for you, your scripts and AI agents.

| Command | What it does |
| --- | --- |
| `orbit list [<state>]` | every orbit and its state, or those in one state, like `running` or `failed` |
| `orbit status <orbit>` | one orbit in detail: state, progress, addresses, log |
| `orbit start <orbit>` | starts it and waits until it runs or answers at its address |
| `orbit stop <orbit>` | stops it and waits until it has ended |
| `orbit restart <orbit>` | stops it if it runs, then starts it |
| `orbit toggle <orbit>` | what its Spotlight launcher does |
| `orbit dismiss <orbit>` | clears the `!` of a failed run |
| `orbit stop-all` | stops every orbit |
| `orbit open <orbit> [<address>]` | opens where it answers: the browser, Screen Sharing or a terminal |
| `orbit output <orbit>` | shows its output in a terminal window that keeps following |
| `orbit logs <orbit> [-f] [-n <lines>]` | prints its latest output |
| `orbit add <name> --command <command>` | adds an orbit; the options are named like the keys of `orbits.json` |
| `orbit edit <orbit> --url <url>` | changes an orbit; what isn't given stays |
| `orbit rename <orbit> <new name>` | renames it; its launcher, log and history follow |
| `orbit delete <orbit>` | removes an orbit that isn't running; asks first unless `--yes` |
| `orbit check [<file>]` | validates `orbits.json` |
| `orbit window`, `orbit settings` | opens Orbit's window, or its settings |

`<orbit>` is an id or a name. With `--json` a command prints JSON instead of text (all but `help` and `logs -f`), and
the exit status tells a failed orbit (1) from an unknown one (3) and a broken `orbits.json` (4). `orbit help` lists
the rest.

Siri, Apple Intelligence and Shortcuts can do all of this too, and ask before they add, edit or delete an orbit. This
support needs Orbit built from source, Xcode and a free Apple Development certificate; **Settings** shows the steps. The everyday ones can
be said as they are: "Start web preview in Orbit", "What is running in Orbit". When Xcode left out Apple's
intermediate certificate that signed yours, Orbit adds it to your login keychain from `scripts/AppleWWDRCAG3.cer`
(from [apple.com/certificateauthority](https://www.apple.com/certificateauthority/)).

## Updates

Orbit updates itself in one of three modes, chosen in **Settings** (`⌘,`): **Automatically**, **Download Only** or
**Manually**, and **Check for Updates** checks at once. It never installs while an orbit is running.

- **Downloaded Orbit** updates from signed releases, the [latest release](https://github.com/tbgihu/orbit/releases/latest):
  it downloads the disk image with `SHA256SUMS` and its signature, and replaces itself in Applications. It never
  installs a release older than itself.
- **Orbit built from source** updates from signed commits of the clone you installed it from, fast-forward only.
  `make update` in the clone updates at once.

**Settings** says which: *Updates from signed releases on GitHub*, or *Updates from signed commits in* the clone's
folder. Each channel prepares its updates in a folder of its own in `~/Library/Caches/Orbit`, and an update keeps
the channel: neither one installs the other's builds.

Either way, Orbit installs only what is signed by a key it trusts: each new commit, or a release's `SHA256SUMS`. The
keys are those of `scripts/allowed_signers` when you installed Orbit, kept in
`~/Library/Application Support/Orbit/allowed_signers`, where no update can change them. Anything else is refused:
**Settings** and `~/Library/Logs/Orbit/Orbit.log` say why, as in *Update not installed: not signed by a trusted
key*, and the Orbit you have keeps running. A new key reaches your Mac only when you install Orbit again.

## Advanced

### Configuration file

Orbits are stored in `~/.config/orbit/orbits.json` (**File › Open Configuration File**), which you can also edit
by hand. See [the examples](orbits.example.json), and [the schema](orbits.schema.json) for every detail.

```json
{ "id": "web", "name": "web preview", "command": "python3 -m http.server 8080" }
```

| Key | Required | Description |
| --- | --- | --- |
| `id` | yes | 1 to 4 letters or digits, unique. Orbit knows an orbit by its id |
| `name` | yes | what you type in Spotlight. To rename an orbit, change this and keep the `id` |
| `command` or `script` | one of the two | what runs; a script file can be anywhere |
| `url` | no | the address this orbit answers at: `http(s)://`, `vnc://`, `ssh://` or `tcp://host:port`, several separated by commas. Left out, Orbit finds a service's addresses by itself, from the ports its processes listen on |
| `openInBrowser` | no | if this orbit serves a web page, it opens in your browser as soon as it answers. Default `true` |
| `cwd` | no | the folder it runs in. Default: a script's own folder, or your home folder for a command |
| `badge` | no | `"abc"`, `{ "symbol": "globe" }` or `{ "shape": "cards", "text": "L" }`. Default: the id as text |
| `kind` | no | `service` (runs until stopped) or `task` (ends by itself). Default: detected |
| `animate` | no | when the satellite turns: `auto`, `starting`, `always` or `off`. Default `auto` |

With `openInBrowser` on, every `http(s)` address in `url` opens. Of the addresses Orbit finds by itself, only those
that serve an HTML page open, so a dev server's other ports (live reload, an API) stay in the menu without a tab.

### What Orbit adds

The command runs as written, by zsh, with the same environment as your terminal (your shell's startup files, `.zshrc`
included), and these additions:

- `GIT_TERMINAL_PROMPT=0`, `SSH_ASKPASS_REQUIRE=never`, `PIP_NO_INPUT=1` and `PYTHONUNBUFFERED=1` in its environment,
  unless already set, so nothing waits for input that can't come and output reaches the log at once.
- `ssh` gets `BatchMode`, `ExitOnForwardFailure` and `ServerAliveInterval=15`, each only where your ssh config and the
  command leave it unset.
- For a task's progress ring, `git clone`, `fetch`, `pull` and `push` get `--progress`, and an `rsync` 3.1 or later gets
  `--info=progress2` unless the command sets its progress level, and with `progress2` also `--no-inc-recursive` unless
  the command sets incremental recursion, so it lists every file before copying and its totals are the whole run's.
  On a very large tree that list takes a moment and some memory.
- With **Open web page when ready** off, the command can't open web pages either, through `open` or `$BROWSER`.

## Privacy and security

Orbit collects nothing and sends nothing anywhere. Apart from checking whether your orbits answer at their own
addresses, its only network traffic is for updates: `git fetch` from the repository you cloned, or the latest
release's files from GitHub for a downloaded Orbit. Your orbits run
with your user's rights, as if you had started them in a terminal; their output is kept in `~/Library/Logs/Orbit`,
at most 10 MB per orbit. See [SECURITY.md](SECURITY.md) for the details
and [DESIGN.md](DESIGN.md) for how it works.

## Uninstall

In **Settings**, **Export Configuration…** saves a copy of your orbits, and **Uninstall Orbit…** removes Orbit and
everything it stored: the app and its Spotlight launchers, the `orbit` command, your orbits
(`~/.config/orbit/orbits.json`), settings, privacy permissions, the signing identity, the keys it trusts for
updates, caches and logs, and for Orbit built from source its clone. It lists all of it and asks first. In the
clone, `make uninstall` does the same. Apple's intermediate certificate stays, since Xcode uses it too.

## License

[Apache License 2.0](LICENSE)
