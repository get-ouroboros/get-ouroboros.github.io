# Updates

Ouroboros checks for a newer version about 10 seconds after it starts and then every 6 hours. The executable asks GitHub for the latest release of `get-ouroboros/ouroboros`; a source checkout compares itself with its upstream branch using `git ls-remote` (it never fetches). To turn the automatic checks off, untick "Check for updates automatically" in the page's Settings (saved in `~/.ouroboros/settings.json`, for every launch), or set `OUROBOROS_NO_UPDATE_CHECK` to anything but `0`, which wins over the setting; "Check now" in the page still works. When a check finds an update, the release executable downloads and installs it in the background, without restarting; a source checkout only reports it (see below).

The page's Settings dialog has an Updates section with the running version, the status of the last check, a link to the release notes and a "Check now" button. While the release executable downloads an update, the section shows its progress and the sidebar shows "Updating…". Installing:

1. downloads the release build for your platform and checks its size and SHA-256 against the release's digest;
2. unpacks it next to the running executable and runs it with `--version` to make sure it works;
3. replaces the executable on disk. The running version carries on as before.

Once the update is in place, the section shows a "v0.x.y downloaded" line with a **Restart** button below the progress bar, the sidebar shows "Update ready" and the terminal prints one line about it. Clicking **Restart** (or sending `/restart` in any composer, offered only once an update has been downloaded) stops the agents and starts the new version, resuming the workspace on the same URL (host, port and token), so open pages reconnect by themselves and reload. The old process stays alive as a small wrapper until the new one exits. Until then, later checks only download a release newer than the one already downloaded.

The executable can only install an update when the release has a build for your platform and digest, and the directory of the executable is writable; otherwise the terminal and the page show where to download the new version. A failed download leaves the current executable untouched: the page shows the reason and an "Update and restart" button that tries again and restarts right away, and the next check tries again too.

## From the terminal

`ouroboros update` does the same without starting the server: it checks for the latest release and, when there is a newer one, downloads, verifies and installs it with the same steps 1–2 above, printing the download progress, then replaces the executable and exits. It does not restart anything: an ouroboros that is already running keeps the old version until you restart it (or send `/restart` in its page once it has downloaded the update itself). When the update can't be installed (no build for your platform, no digest, or a read-only directory), it prints where to download the new version and exits with status 1. `ouroboros update --check` only reports whether an update is available. Both work even when automatic checks are turned off. To start a task that begins with the word "update", put `--` first: `ouroboros -- update the changelog`.

## Source checkouts

A source checkout cannot update itself from the page. It reports that its upstream branch has new commits; update it with `git pull && bun install && bun run build`, then restart ouroboros.
