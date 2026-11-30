![Joules! in a System 7 menu bar](docs/banner.png)

# Joules!

A battery meter for the macOS menu bar. It shows how long you have left on battery, or how long
until it's full while charging, right next to the battery icon. Mac OS X used to do this until
Sierra dropped it.

Click it and you get what ThinkPad's old Power Manager showed: watts going in or out, how worn the
battery is, cycle count, and a graph of the last few hours.

It only reads the battery. No Dock icon, no network access, no helper, no admin password, and it
never touches how your Mac charges.

## Install

Needs macOS 14 or later and the Command Line Tools (`xcode-select --install`). You don't need Xcode.

```sh
git clone https://github.com/felinefireman/joules.git
cd joules
./scripts/build.sh install
```

That builds `Joules.app`, copies it to `/Applications` and starts it. Turn on "Open at login" in its
settings. If it doesn't show up, your menu bar is probably full: allow it under
System Settings → Menu Bar and ⌘-drag it next to the battery icon.

## The menu bar

By default you get the gauge and the time. You can switch to time only, gauge only, or gauge and
percentage, and have the time read `2:41 left`, `(2:41)` like the old days, or just `2:41`.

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

## How it works

The time and charge come from IOKit's power sources API, so it's the same estimate macOS uses.
Everything else comes from the `AppleSmartBattery` entry in the IORegistry; run
`ioreg -rn AppleSmartBattery` to see what's in there.

It doesn't poll while the popover is closed. It waits for macOS's power-change notifications and
checks once a minute in case one is missed. History is a small JSON file in
`~/Library/Application Support/Joules`: one point a minute, the last 24 hours.

The icon and the banner above are drawn pixel by pixel in `scripts/art.swift`.
`scripts/art.sh` regenerates them.

## License

MIT
