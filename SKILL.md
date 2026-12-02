---
name: mac-battery-drain
description: Diagnose and fix fast battery drain on a MacBook, especially after a macOS update. Measures first (CPU, sleep blockers, battery draw in watts), names the real culprits in plain English, applies safe fixes only with the user's OK, and shows before vs after. Use when the user says their Mac battery is draining, "battery life is terrible since the update", "my MacBook is hot", "fan is loud", "what is using my battery", or asks to optimise battery life.
---

# Mac battery drain

Fix battery drain on a MacBook by measuring, not guessing. Most drain after a macOS update comes from a short list of background jobs. Find which ones are actually running on this Mac, then fix only those.

## Rules

- **Measure before changing anything.** Never recommend a fix the measurements do not support.
- **Ask before every change.** Quitting an app, turning off a feature, or running a command with `sudo` all need the user's yes first. Reading settings needs no permission.
- **Give the undo for every change.** In the same message as the change.
- **Never type the user's password.** Commands that need `sudo` are handed to the user to run in their own Terminal.
- **Plain English.** Assume the user is not technical. Name the process, then say what it is in one short phrase.
- **Estimates are estimates.** When giving a "% battery saved" figure, say it is a typical-Mac estimate unless you measured it on this Mac.

## Step 1: Measure

Run the bundled read-only script. It changes nothing and needs no password:

```bash
bash <skill-dir>/scripts/diagnose.sh 30
```

The argument is the CPU sampling window in seconds. It reports: macOS version, uptime, battery %, battery health, live power draw in watts, Low Power Mode, top CPU users, sleep blockers, the known post-update culprits, Spotlight and Siri status, app process counts, and displays.

If the script is missing, run the same checks by hand: `uptime`, `pmset -g batt`, `pmset -g`, `top -l 2 -s 30 -o cpu -n 20 -stats pid,command,cpu,power,time`, `pmset -g assertions`, `mdutil -s /`.

Note the **load average** and **instant draw (W)**. These are the before numbers.

## Step 2: Read the results

### First, how long since the reboot or update?

If uptime is under about 15 minutes, or the update was in the last day or two, heavy background work is partly expected. macOS re-indexes and re-downloads after an update. Say so, and suggest plugging in for a few hours to let it finish, before turning things off. If the same processes are still hot a day after the update, they are stuck and the fixes below apply.

If uptime is over a week, a restart alone often clears stuck jobs. Recommend it first.

### Known culprits

Match what is hot (over ~20% CPU for a sustained sample) against this table.

| Process | What it is | Fix (ask first) |
|---|---|---|
| `mobileassetd` | Downloading system assets: Apple Intelligence models, voices, fonts, update files | Restart. If still hot: plug in and let it finish. If it never finishes: user runs `sudo killall mobileassetd` (it restarts itself cleanly) or turns off Apple Intelligence |
| `mds`, `mds_stores`, `mdworker_shared`, `corespotlightd` | Spotlight building its search index | Plug in and let it finish. If it churns for days (common with code folders, `node_modules`, synced folders): exclude folders in System Settings > Spotlight > Search Privacy, or turn indexing off with `sudo mdutil -a -i off` (undo: `sudo mdutil -a -i on`). Off means Finder and Mail search get weaker |
| `photoanalysisd`, `mediaanalysisd` | Photos scanning faces and objects | Plug in overnight with Photos closed. It finishes on its own |
| `siriactionsd`, `siriknowledged`, `generativeexperiencesd`, `intelligenceplatformd` | Siri and Apple Intelligence indexing apps and content | Usually settles within an hour after boot. If not: turn Siri off in System Settings > Siri (or Apple Intelligence & Siri). Without UI: `defaults write com.apple.assistant.support "Assistant Enabled" -bool false` (undo: `-bool true`) |
| `softwareupdated` | Checking or downloading another update | Let it finish on power |
| `cloudd`, `bird`, `fileproviderd` | iCloud Drive and CloudKit syncing | If hot for a long time, check whether iCloud storage is full (System Settings shows "iCloud Storage Full"). Free space or turn off the stuck sync. If they are near 0%, leave them alone |
| `kernel_task` | Mac slowing itself down because it is hot | Not the cause. Fix whatever is making it hot |
| `WindowServer` | Drawing the screen | High with many windows, external displays, transparency, or 120Hz. Fixes: Displays > Refresh Rate 60 Hz; Accessibility > Display > Reduce transparency + Reduce motion |
| Chrome / Edge renderers | Browser tabs | Close tabs; turn on Energy Saver at `chrome://settings/performance` |
| Teams, Zoom, Slack, Discord, WhatsApp, Signal | Chat apps built on web tech, each runs several processes | Quit the ones not in use |
| `caffeinate` | Something is deliberately keeping the Mac awake | Find its parent with `ps -o ppid= -p <pid>` then `ps -o command= -p <ppid>`, and tell the user which app started it |

### Sleep blockers

In the `SLEEP BLOCKERS` section, ignore `powerd ... while display is on` (normal). Anything else holding `PreventUserIdleSystemSleep` for a long time stops the Mac sleeping with the lid open: music playback, `caffeinate`, a download, Handoff. Name each one.

### Battery health

If health is under 80% or cycle count is high (over ~1000), the battery itself has worn out and no setting will fully fix it. Say so plainly. System Settings > Battery > Battery Health shows Apple's own verdict.

## Step 3: Report and recommend

Tell the user, short:

1. The top 3-5 drains, each as: name, what it is, CPU %, and whether it is expected (post-update) or stuck.
2. A ranked fix list, biggest battery gain first. Typical-Mac estimates of extra battery life:
   - Stuck background job (mobileassetd, Spotlight, Photos analysis): can be +50% or more when it is the main culprit
   - Screen brightness 100% to 50%: +15-25%
   - Quit idle chat and meeting apps: +5-10%
   - Browser energy saver + fewer tabs: +5-10%
   - Low Power Mode on (System Settings > Battery): +10-20% if it is off
   - Refresh rate 60 Hz: +2-5%
   - Reduce transparency and motion: +1-5%
   - Keyboard backlight off: +1-3%
3. Which fixes you can do now (with their OK) and which need them to click in System Settings or run a `sudo` command.

## Step 4: Apply fixes

Only the ones the user agrees to. For each one:

- Say exactly what will change and how to undo it.
- Quit apps with `osascript -e 'quit app "App Name"'`, never `kill -9`.
- For System Settings changes, give the exact click path. You can open the pane for them, for example `open "x-apple.systempreferences:com.apple.Siri-Settings.extension"`.
- For `sudo` commands, print the command and ask the user to paste it into Terminal themselves.

## Step 5: Measure again

Wait 1-2 minutes after the last change, then run the script again. Show before vs after for:

- load average
- instant draw (W)
- battery time remaining
- the processes that were hot

If a fix made no measurable difference, say so. Do not claim a fix worked without the numbers.
