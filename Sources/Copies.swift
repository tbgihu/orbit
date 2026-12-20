import AppKit
import Security

/// One Orbit per Mac, in one place. Orbit built from source and a downloaded Orbit are the same app to macOS, with
/// one bundle identifier, so they share the settings, the orbits, the launchers and the `orbit` command, and both are
/// installed as /Applications/Orbit.app, or ~/Applications/Orbit.app for a user who can't write to /Applications
/// (`applications` in scripts/lib.sh). An Orbit installed anywhere else moves there by itself at launch
/// (`relocate`). Opened by a person from its disk image, or the place macOS runs a download from before it is moved,
/// Orbit offers to move itself to Applications. When another copy of the same channel is installed, the newer one
/// stays, the one in /Applications when both are the same build: the other one opens it and quits, and it moves the
/// other one to the Trash, never deleted, and says so. One channel is installed at a time (`Channel`): a release
/// opened where Orbit built from source is installed asks once whether to switch (`decide`).
@MainActor
enum Copies {
    /// Where Orbit is installed, in the order of preference among copies of the same build: /Applications, the
    /// Applications folder in the home folder, and beside the launchers, where only an Orbit built from source was.
    static let app = Build.path(.app), fallback = Build.path(.fallback)
    static let former = Build.path(.launchers).appending(path: "Orbit.app")
    private static let places = [app, fallback, former]

    /// Where Orbit belongs on this Mac: /Applications when this user can write to it, as an administrator can.
    static var home: URL {
        FileManager.default.isWritableFile(atPath: app.deletingLastPathComponent().path) ? app : fallback
    }

    /// One installed Orbit: where it is, its build number, and the channel it was installed from.
    struct Copy: Equatable {
        let url: URL
        let build: Int
        let channel: Channel
    }

    /// This Orbit.
    static let mine = read(Bundle.main.bundleURL) ?? Copy(url: Bundle.main.bundleURL, build: 0, channel: Build.channel)

    /// Whether this Orbit is the installed one, which keeps the launchers and the `orbit` command.
    static var installed: Bool { same(mine.url, app) || same(mine.url, fallback) }

    /// Whether this Orbit is installed where it does not belong: beside the launchers, or in ~/Applications while
    /// this user can write to /Applications. It moves at launch (`relocate`), unless an Orbit of the other channel
    /// is installed, which only a person may replace (`settle`).
    static var misplaced: Bool {
        (same(mine.url, former) || same(mine.url, fallback) && same(home, app)) && others().allSatisfy { $0.channel == mine.channel }
    }

    private static func same(_ one: URL, _ other: URL) -> Bool {
        one.standardizedFileURL.resolvingSymlinksInPath().path == other.standardizedFileURL.resolvingSymlinksInPath().path
    }

    /// The Orbit at `url`, unless it is no Orbit, or a launcher.
    static func read(_ url: URL) -> Copy? {
        guard let info = NSDictionary(contentsOf: url.appending(path: "Contents/Info.plist")),
              info["CFBundleIdentifier"] as? String == Build.identifier, info[Build.Key.task.rawValue] == nil
        else { return nil }
        return Copy(url: url, build: Int(info["CFBundleVersion"] as? String ?? "") ?? 0,
                    channel: Channel(info as? [String: Any] ?? [:]))
    }

    /// Every other installed Orbit.
    static func others() -> [Copy] {
        places.filter { !same($0, mine.url) }.compactMap(read)
    }

    /// Which of `copies` stays: the newest, and among the newest the one in the first of `places`.
    static func winner(_ copies: [Copy]) -> Copy? {
        func rank(_ copy: Copy) -> Int { places.firstIndex { same($0, copy.url) } ?? places.count }
        return copies.max { ($0.build, -rank($0)) < ($1.build, -rank($1)) }
    }

    /// Moves this Orbit to where it belongs once it has quit (`relocate` in scripts/lib.sh, which every build
    /// carries), then hands the Orbit there each of `reopen`. The caller quits right after. False when the move
    /// could not start, and this Orbit carries on where it is.
    static func relocate(reopen: [String]) -> Bool {
        Runtime.log("moving \(mine.url.path) to \(home.path)")
        return library("relocate", [String(getpid()), mine.url.path] + reopen, log: true)
    }

    /// What a person opening this Orbit settles, by the other installed copies (`decide`).
    enum Decision: Equatable {
        /// Nothing: no other copy, or this Orbit is not installed and is no release.
        case stay
        /// This release is not installed, and no Orbit built from source is: offer to move it to Applications.
        case offerMove
        /// This release meets Orbit built from source, `source`: ask whether to switch, once.
        case ask(source: Copy)
        /// `copy` is the Orbit to keep: open it and quit. An installed Orbit built from source defers to an
        /// installed release this way, which then asks.
        case open(Copy)
        /// This Orbit is the one to keep: move `copies`, of its channel, to the Trash.
        case retire([Copy])
    }

    /// What this Orbit, `mine`, does about the `others` installed, when `installed` itself.
    static func decide(_ mine: Copy, _ others: [Copy], installed: Bool) -> Decision {
        let sources = others.filter { $0.channel == .source }, releases = others.filter { $0.channel == .release }
        if mine.channel == .release, let source = winner(sources) { return .ask(source: source) }
        if mine.channel == .release, !installed { return .offerMove }
        guard installed else { return .stay }
        if mine.channel == .source, let release = winner(releases) { return .open(release) }
        guard let winner = winner([mine] + others) else { return .stay }
        if !same(winner.url, mine.url) { return .open(winner) }
        return others.isEmpty ? .stay : .retire(others)
    }

    /// Asks a person who opened Orbit to move it to Applications when it runs from where it can't stay, and settles
    /// which Orbit stays when another is installed. True when this Orbit is on its way out, having opened the one
    /// to use.
    static func settle() -> Bool {
        switch decide(mine, others(), installed: installed) {
        case .stay: return false
        case .offerMove: return offerMove()
        case .ask(let source): return askSwitch(source)
        case .open(let copy):
            Runtime.log("\(copy.url.path) is the Orbit to keep, so this one opens it")
            return open(copy.url)
        case .retire(let others): return retireOthers(others)
        }
    }

    /// Moves `others` to the Trash, links the `orbit` command to this Orbit and says so. False: this Orbit stays.
    private static func retireOthers(_ others: [Copy]) -> Bool {
        let retired = others.filter(retire)
        guard !retired.isEmpty else { return false }
        link(mine.url)
        let alert = NSAlert()
        alert.messageText = "Another Orbit moved to the Trash"
        alert.informativeText = retired.map { "Orbit kept this copy, build \(mine.build), and moved \($0.channel.kind), "
            + "build \($0.build) from \(tilde($0.url.deletingLastPathComponent())), to the Trash." }
            .joined(separator: " ") + " Your orbits and settings stay."
        NSApp.bringToFront()
        alert.runModal()
        return false
    }

    /// Copies this Orbit to Applications, checks the copy's signature, clears the copy of the download's
    /// quarantine (this Orbit was allowed to open already), then opens it; it moves any older Orbit to the Trash
    /// itself (`settle`). The one in Applications stays when it is newer.
    private static func offerMove() -> Bool {
        let target = home
        let there = read(target)
        let alert = NSAlert()
        alert.messageText = "Move Orbit to Applications"
        if let there, there.build > mine.build {
            alert.informativeText = "Orbit is running from where it was downloaded, and Applications already has a "
                + "newer Orbit (build \(there.build), this one is \(mine.build)). Use that one, and eject or delete this copy."
            alert.addButton(withTitle: "Open the Newer Orbit")
            alert.addButton(withTitle: "Not Now")
            NSApp.bringToFront()
            guard alert.runModal() == .alertFirstButtonReturn else { return false }
            return open(target)
        }
        alert.informativeText = "Orbit is running from its disk image or the Downloads folder, where it can't keep "
            + "its Spotlight launchers, the orbit command or its updates. Move it to \(tilde(target.deletingLastPathComponent())), "
            + "or drag it there in Finder and open it from there."
            + (there == nil ? "" : " It replaces the Orbit there (build \(there!.build)). Your orbits and settings stay.")
        alert.addButton(withTitle: "Move to Applications")
        alert.addButton(withTitle: "Not Now")
        NSApp.bringToFront()
        guard alert.runModal() == .alertFirstButtonReturn else { return false }
        return moveHome()
    }

    /// Asks once whether to switch this Mac from Orbit built from source, `source`, to this release. Switch to
    /// Release puts this Orbit where Orbit belongs, in place of the one there, moves every other copy to the Trash,
    /// and links the `orbit` command and the launchers to it; the orbits, settings and pinned keys stay. Keep Source
    /// Build moves this copy to the Trash, or leaves it where it can't be moved from, as on its disk image, and opens
    /// `source`. Either way one Orbit stays installed, and one runs. True when this Orbit is on its way out.
    private static func askSwitch(_ source: Copy) -> Bool {
        let alert = NSAlert()
        alert.messageText = "Switch to the Release of Orbit?"
        alert.informativeText = "This Mac has Orbit built from source in \(tilde(source.url.deletingLastPathComponent())), "
            + "which updates from its clone. The release updates from signed releases on GitHub instead. One Orbit is "
            + "installed at a time, so switching replaces the build from source. Your orbits and settings stay."
        alert.addButton(withTitle: "Switch to Release")
        alert.addButton(withTitle: "Keep Source Build")
        NSApp.bringToFront()
        guard alert.runModal() == .alertFirstButtonReturn else {
            Runtime.log("kept Orbit built from source at \(source.url.path), so this release quits")
            let movable = (try? mine.url.resourceValues(forKeys: [.volumeIsReadOnlyKey]))?.volumeIsReadOnly != true
            if movable { _ = retire(mine) }                              // else on its disk image: it stays there
            link(source.url)                                             // this release may have linked it at launch
            return open(source.url)
        }
        Runtime.log("switching from Orbit built from source at \(source.url.path) to this release")
        guard installed else { return moveHome(retiring: true) }
        guard others().filter({ !retire($0) }).isEmpty else { return false }
        link(mine.url)
        return misplaced && relocate(reopen: [Request.window.url.absoluteString])
    }

    /// Copies this Orbit to where it belongs, in place of any Orbit there, checks the copy's signature, clears the
    /// copy of the download's quarantine (this Orbit was allowed to open already), then opens it. With `retiring`,
    /// every other installed copy goes to the Trash first, whatever its build; otherwise the Orbit opened settles
    /// that itself (`settle`).
    private static func moveHome(retiring: Bool = false) -> Bool {
        let target = home
        let fm = FileManager.default
        let staged = target.deletingLastPathComponent().appending(path: ".Orbit.app.new")
        do {
            try? fm.removeItem(at: staged)
            try fm.copyItem(at: mine.url, to: staged)
            guard valid(staged) else { throw CocoaError(.fileReadCorruptFile) }
            unquarantine(staged)
            if read(target) != nil { try fm.trashItem(at: target, resultingItemURL: nil) }
            try fm.moveItem(at: staged, to: target)
        } catch {
            try? fm.removeItem(at: staged)
            fail("Orbit could not be moved to Applications", "\(error.localizedDescription) Drag Orbit to Applications in Finder instead.")
            return false
        }
        Runtime.log("moved Orbit to \(target.path)")
        if retiring { places.filter { !same($0, target) }.compactMap(read).forEach { _ = retire($0) } }
        return open(target)
    }

    /// Whether the app at `url` has a valid signature, all of it.
    private static func valid(_ url: URL) -> Bool {
        var code: SecStaticCode?
        guard SecStaticCodeCreateWithPath(url as CFURL, [], &code) == errSecSuccess, let code else { return false }
        let flags = SecCSFlags(rawValue: kSecCSCheckAllArchitectures | kSecCSCheckNestedCode | kSecCSStrictValidate)
        return SecStaticCodeCheckValidity(code, flags, nil) == errSecSuccess
    }

    /// Clears the download's quarantine from Orbit's own copy of itself, which macOS otherwise translocates again.
    private static func unquarantine(_ url: URL) {
        let xattr = Process()
        xattr.executableURL = URL(filePath: "/usr/bin/xattr")
        xattr.arguments = ["-dr", "com.apple.quarantine", url.path]
        xattr.standardError = FileHandle.nullDevice
        if (try? xattr.run()) != nil { xattr.waitUntilExit() }
    }

    /// Forgets `copy` in Launch Services and moves it to the Trash. False, having said why, when it could not.
    private static func retire(_ copy: Copy) -> Bool {
        let lsregister = Process()
        lsregister.executableURL = URL(filePath: Build.value(.lsregister))
        lsregister.arguments = ["-u", copy.url.path]
        lsregister.standardError = FileHandle.nullDevice
        if (try? lsregister.run()) != nil { lsregister.waitUntilExit() }
        do {
            try FileManager.default.trashItem(at: copy.url, resultingItemURL: nil)
            Runtime.log("moved \(copy.url.path) to the Trash, keeping one Orbit")
            return true
        } catch {
            fail("\(copy.url.lastPathComponent) could not be moved to the Trash",
                 "\(error.localizedDescription) Move \(tilde(copy.url)) to the Trash yourself.")
            return false
        }
    }

    /// Links the `orbit` command to the Orbit at `url`, as an install does (`link_command` in scripts/lib.sh).
    private static func link(_ url: URL) { _ = library("link_command", [url.path], log: false) }

    /// Runs `function` of scripts/lib.sh, which every build carries, with `arguments`. A logged function runs on
    /// after this Orbit quits, its output in Orbit.log; any other is waited for. False when it could not start.
    private static func library(_ function: String, _ arguments: [String], log: Bool) -> Bool {
        guard let lib = Bundle.main.url(forResource: "lib", withExtension: "sh") else { return false }
        let zsh = Process()
        zsh.executableURL = URL(filePath: "/bin/zsh")
        zsh.arguments = ["-c", "source \"$0\" && \(function) \"$@\"", lib.path] + arguments
        zsh.currentDirectoryURL = URL(filePath: "/")
        let output = log ? FileHandle(forWritingAtPath: Runtime.logFile("Orbit")) : nil
        output?.seekToEndOfFile()
        zsh.standardOutput = output ?? FileHandle.nullDevice
        zsh.standardError = output ?? FileHandle.nullDevice
        guard (try? zsh.run()) != nil else { return false }
        if !log { zsh.waitUntilExit() }
        return true
    }

    private static func open(_ app: URL) -> Bool {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: app, configuration: configuration) { _, _ in }
        return true
    }

    private static func fail(_ title: String, _ text: String) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = title
        alert.informativeText = text
        alert.runModal()
    }

    /// `url`'s path, written from ~ when it is in the home folder.
    static func tilde(_ url: URL) -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return url.path.hasPrefix(home + "/") ? "~" + url.path.dropFirst(home.count) : url.path
    }
}
