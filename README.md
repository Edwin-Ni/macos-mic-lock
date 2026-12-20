# macOS mic lock

Keeps your MacBook's built-in microphone as the default input, so connecting
AirPods doesn't drop them into low-quality audio.

Bluetooth headphones can't play high-quality audio while their microphone is in
use. macOS likes to select that microphone when they connect. mic-lock switches
the input straight back and leaves the output alone. Stays running even after restarting

## Install

Requires an Apple silicon MacBook and the Xcode Command Line Tools
(`xcode-select --install`).

```sh
make install     # build, install and start now and at every login
make status      # check that it is running
make uninstall   # stop and remove it
```

## Good to know

- It overrides **every** other input, including USB microphones. Run
  `make uninstall` if you want to use one.
- It controls the system default. If an app such as Zoom or Teams has the
  AirPods microphone chosen in its own settings, change that to the built-in
  microphone or "Same as System".
- With the lid closed, the built-in microphone can't hear you.

## Resources and security

- Event-driven: it sleeps until Core Audio reports a change, and never polls.
- Never opens an audio stream, and needs no microphone permission.
- Runs as your user, without root, in the macOS App Sandbox with no network or
  user file entitlements, and with the hardened runtime enabled.
- No third-party dependencies. All the code is in `main.swift`.

It is built and ad-hoc signed on your own Mac, so macOS may describe the
background item as coming from an unidentified developer.
