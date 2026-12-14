# Desktop Time

See how long you've spent on the current macOS virtual desktop (Space) today. The menu bar shows your active time as `1h 23m`. Switch Spaces and the counter switches with you.

## Install

1. [Download the Desktop Time ZIP from GitHub Releases](https://github.com/Hades32/desktop-time-counter/releases/latest). The app targets macOS 13 or later on Apple silicon and Intel Macs.
2. Unzip the file and move `Desktop Time.app` to Applications.
3. Open the app. Look for `0h 0m` in the menu bar, not the Dock.

The download uses an ad hoc signature. Apple has not notarised it, so macOS may block it. You can [build the app from source](#build-from-source) instead.

Desktop Time starts at login by default. Select the counter and turn off **Launch at Login** to change this.

## How time is counted

Desktop Time counts time while your Mac is awake and unlocked and you've used the keyboard or mouse in the last 60 seconds. That includes the first minute after you stop typing or moving the mouse.

Only one Space counts at a time, even with multiple displays. The app uses the Space macOS reports as active. Each day starts at local midnight.

Select the counter to:

- compare today's totals across Spaces
- open **History** to see daily totals and the breakdown by Space
- reset today's time for the current Space without changing other Spaces or past days

## Privacy and storage

Desktop Time checks how long ago you used the keyboard or mouse. It does not record keystrokes, pointer positions or which apps you use.

The app saves dates, Space identifiers, labels and elapsed seconds locally in `~/Library/Application Support/Desktop Time/history.json`. It does not send data over the network.

## Compatibility

Desktop Time uses private macOS APIs to identify Spaces. A macOS update could change these APIs. If the app cannot identify the active Space, it shows `Space ?` and pauses tracking.

## Build from source

Use a Mac with Swift 6 and the Xcode command line tools. The app has no third-party dependencies.

```sh
git clone https://github.com/Hades32/desktop-time-counter.git
cd desktop-time-counter
make test
make install
open "$HOME/Applications/Desktop Time.app"
```

Run `make release` to build a universal ZIP in `.build/` without installing it.

## Licence

[MIT](LICENSE)
