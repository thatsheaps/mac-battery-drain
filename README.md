# mac-battery-drain

A Claude Code skill that diagnoses and fixes fast battery drain on a MacBook, especially after a macOS update.

It measures first (what is using CPU, what is stopping the Mac from sleeping, live power draw in watts averaged over the sample, hours on a full charge, screen brightness), explains the culprits in plain English, applies fixes only after you say yes, and shows before vs after numbers.

## What it catches

- `mobileassetd` stuck downloading Apple Intelligence models, voices or update files
- Spotlight re-indexing for hours or days (`mds`, `mds_stores`)
- Photos analysis after an update (`photoanalysisd`, `mediaanalysisd`)
- Siri and Apple Intelligence background indexing (`siriactionsd` and friends)
- iCloud sync stuck when storage is full
- Music or video playing in a browser tab instead of the native app
- Chat apps that look closed but keep running in the background (Teams, Slack and friends)
- Apps reopened by the restart dialog's "Reopen windows when logging back in" box
- Browsers with heavy tabs, apps keeping the Mac awake
- Screen settings that make `WindowServer` work hard
- A worn-out battery, so you know when no setting will fix it

## Install

```bash
git clone https://github.com/thatsheaps/mac-battery-drain ~/.claude/skills/mac-battery-drain
```

Then in Claude Code, say "my battery is draining fast" or run `/mac-battery-drain`.

## Run the check without Claude

The diagnosis script is read-only, changes nothing and needs no password:

```bash
bash ~/.claude/skills/mac-battery-drain/scripts/diagnose.sh 30
```

## Safety

- Reading settings needs no permission. Every change (quitting an app, turning off a feature) is asked first, with how to undo it.
- Commands that need your admin password are printed for you to run yourself. The skill never types your password.

## License

MIT
