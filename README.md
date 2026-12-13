![Joules!: Mac OS X's battery time meets the ThinkPad power gauge](docs/banner.png)

# Joules!

A battery meter for the macOS menu bar that takes the best of two old favorites: the time left
that Mac OS X showed next to its battery icon (until Sierra dropped it), and the detail ThinkPad's
Power Manager gave you: watts going in or out, how worn the battery is, cycle count, and a graph of
the last few hours.

It only reads the battery. No Dock icon, no helper, no admin password, and it never touches how
your Mac charges.

## Install

Download `Joules.zip` from the [latest release](https://github.com/felinefireman/joules/releases/latest),
unzip it, and drag `Joules.app` into Applications. It runs on macOS 14 or later, on Apple Silicon and Intel.

Joules! isn't notarized by Apple (that takes a paid developer account), so the first time you open
it macOS will say it can't verify the developer. Pick one:

- **Open Anyway:** try to open it once, then go to System Settings → Privacy & Security, scroll down
  to the message about Joules!, and click Open Anyway.
- **Terminal:** remove the download quarantine, then open it normally:
  ```sh
  xattr -dr com.apple.quarantine /Applications/Joules.app
  ```
- **Build it yourself:** the build script signs it on your Mac, so macOS doesn't ask. You need the
  Command Line Tools (`xcode-select --install`), not Xcode:
  ```sh
  git clone https://github.com/felinefireman/joules.git
  cd joules
  ./scripts/build.sh install
  ```

You only do this once. Updates install themselves (see below) and open without asking.

## Setup

The first time it opens, Joules! asks how to share the menu bar with Apple's own battery icon:

- **Joules! does it all:** the gauge, percentage and time come from Joules!, and Apple's icon is
  switched off so you don't see two batteries.
- **Time next to Apple's icon:** Apple's icon shows the charge with the percentage inside it, and
  Joules! adds the time beside it.

The setup window has the switches for Apple's icon (shown or hidden, percentage on or off), so you
don't have to dig through System Settings. They're the same settings as in Control Center; the menu bar
blinks once when one changes. To run setup again, click Joules! and open Settings.

## The menu bar

Pick what shows: gauge, percentage and time, or any part of that. The time can read `2:41 left`,
`(2:41)` like the old days, or just `2:41`.

The gauge gets a bolt while charging and a plug when it's plugged in but not charging (full, or
Optimized Battery Charging holding it at 80%). It turns red below your low-battery level.

Right after you plug in or unplug, macOS takes a minute to work out an estimate. Until it does
you'll see `–:––`.

## The popover

<img src="docs/popover.png" alt="The Joules! popover: 2:36 to full, 24.1 W into the battery, 82% health, 301 cycles, and charge and power graphs" width="320">

- charge as a ten-cell bar
- watts going into or out of the battery, and what the adapter is rated for
- health: what the battery holds when full now, against what it held new
- cycles, voltage, and temperature (not every Mac reports it)
- charge and power draw over the last 1, 6 or 24 hours

It can also notify you at a low and a critical level (20% and 10% to start), and when charging stops.

## Updates

Joules! checks this repo's latest release when it starts and every six hours. When there's a new
one, the popover tells you, and Update downloads it, checks it against the SHA-256 GitHub lists for
the file, replaces the app and restarts it. That request to GitHub is the only network traffic
Joules! makes, and you can turn it off in Settings.

## How it works

The time and charge come from IOKit's power sources API, so it's the same estimate macOS uses.
Everything else comes from the `AppleSmartBattery` entry in the IORegistry; run
`ioreg -rn AppleSmartBattery` to see what's in there.

It doesn't poll while the popover is closed. It waits for macOS's power-change notifications and
checks once a minute in case one is missed. History is a small JSON file in
`~/Library/Application Support/Joules`: one point a minute, the last 24 hours.

`scripts/art.sh` redraws the banner (with the app's own gauge code) and the icon. Releases are
built by `.github/workflows/release.yml` when a `v*` tag is pushed.

## License

MIT
