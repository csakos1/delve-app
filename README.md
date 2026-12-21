# delve-app

Android client for **Delve**, a personal AI agent that runs on one Arch Linux desktop
(Qwen3.8-27B via llama.cpp, Hermes Agent and [`delve-backend`](https://github.com/csakos1/delve-backend)),
reached over Tailscale only.

## Status

- A1: theme, models, local database, navigation shell.
- A2: pairing (server URL + one-time code), session handling (401 → back to pairing,
  server too old → blocking screen), Settings (server, device, thinking route, versions,
  unpair).
- A3: WebSocket client — connection state machine, events into the local database,
  resume and reload, outbox, connection log (Settings → Connection).
- A4a: conversation list — newest first with preview, context fill, running / queued /
  approval markers; swipe to archive (with Undo), search, paging, empty state, first-load
  skeleton, reconnecting banner; More → Archived chats (swipe to restore).
- A4b: the chat — messages, runs on a rail (interim remarks, tool step cards in every
  state, Markdown answers; above 8 steps the earlier finished ones fold into one row,
  "81 earlier steps · 2 failed", a tap opens them), the streaming run overlaid live, failed runs with Retry,
  the composer (outbox states, Stop, queue note), context warning, new chat. While a
  run goes its last line is three dots turning round a centre, each in turn
  brightening and moving out from it, with a word for the run (Delving, Pondering, …,
  the same for the whole run) and its time – `12s`, `1m 05s`, `1h 02m`
  (`lib/ui/widgets/run_pulse.dart`; the assistant shows the same; still with reduced
  motion); waiting for an approval it is `waiting for approval · 1m 05s`.
- A5a: approvals in the chat — the approval card in place of the waiting step (class,
  command verbatim, countdown to the agent's deadline, Allow once / Deny / Allow for
  session), the late-approval card once the agent stopped waiting, how an answered
  approval ended on its step. Answers go over the socket and are never queued: without
  a live connection the buttons are off.
- A5b: the Approvals tab — pending (nearest deadline first), expired in the agent but
  still approvable (late approval starts a follow-up run), recent answers with who and
  when; Allow once / Deny / ⋯ (Allow for session, Open chat), reloaded on open and on
  pull. The inbox answers over REST. In the chat, a follow-up run's prompt reads as
  "Follow-up run: approved" with its command.
- A6: Thinking — the pill in the composer (per chat, saved on the server; for a new
  chat sent with its first message), the thinking block (live clock and tokens, then
  "Thought for …" opening the reasoning); usage — the context chip in the chat top bar (ring and percent, warning
  above 75 %, the live sample while a run goes) opening the Usage sheet
  (totals, context, runs with prefill, generation and first-token time).

- B1: notifications — FCM data messages from the backend turned into Android
  notifications here: an approval ("Approval needed · <class>", the command, a countdown
  to the agent's deadline; Allow once / Deny / Open — Allow once opens the app, so a
  locked phone asks to unlock first, Deny works from the lock screen), updated when the
  agent stops waiting and removed once the approval is answered anywhere; "Run finished"
  while the app is in the background. Settings → Notifications switches (stored on the
  server per device), permission and availability banners. The socket pings every 20 s
  and closes 3 s after the app goes to the background, so the server knows when to push.
  The chat list falls back to the server's preview for chats never opened here.

- B2: the Dashboard — the connection and the Lake Balaton water level: the latest
  scheduled reading (station and lake average, the change against yesterday) and the
  week as a chart (drawn by hand: the station line with its area, the lake average
  dashed). Cards arrive as `card.new` and load over REST when the tab opens or on pull;
  the agent's own water cards stay out of the chart. Settings → Water level turns on a
  notification after each scheduled reading.

- B3: System (More → System, and a System card on the Dashboard) — Hermes (degraded with
  the reason, e.g. the disk), llama-server (state since when, model, context, slots, last
  generation speed), the run queue and the GPUs (temperature, power, memory). Stop asks
  first and says what happens: the active run is stopped, queued messages wait until
  llama-server is started again (from here, or anywhere - the server notices). The screen
  asks again every 10 s while open; `system.updated` arrives over the socket. Without the
  server's privileged helper the view says so and offers no stop/start.

- M3a: the local model (design 25) — the desktop runs one model at a time; the Model row
  on both System cards opens "Local models", the presets the desktop lists (name and
  quantization, context, size, image input, thinking; what cannot be loaded says why).
  A pick asks first (and says when a run is stopped or messages wait), then the card
  shows "switching" with the time since the desktop started. While llama-server is
  stopped a pick only changes what Start loads. A switch that failed stays as a banner
  with the reason and a command to copy until it is dismissed; when going back failed
  too, there is no Dismiss and Start is on the card. Presets are files on the desktop;
  the app never edits them.
  M3b: the chat follows the loaded model - the Usage sheet names the model of the last
  answer (and of each run when there were several), the "+" sheet offers no photo to a
  model without image input, the Thinking pill is locked on or gone when the model
  always or never thinks; a failed switch is also a notification (its own "System"
  channel, a switch in Settings → Notifications).

- B4: Schedules (More → Schedules) — the morning brief and the prompt schedules, each with
  its timing in words, next and last run, an on/off switch and Run now. The editor sets
  the timing as daily times, weekdays at a time, or plain cron (Budapest time; several
  daily times share the minute past the hour), the prompt, a new or a fixed chat and
  thinking; the brief takes only its timing. The list is kept in memory, loaded when the
  screen opens and kept current by `schedule.updated` / `schedule.deleted`. The Dashboard
  shows the latest morning brief (uptime, package updates, open incidents, llama-server,
  last boot); Settings → Morning brief turns on its notification.

- B5: Observability (More → Observability) — for 24 h, 7 d or 30 d: generation and prefill
  speed (prefill only for prompts of 500 tokens or more), queue length, approval latency
  (median per bucket), cache hit ratio, tokens per day, GPU temperature and power (from the
  server's 60 s samples, kept 30 days). The server computes the buckets (Budapest time);
  the charts are drawn by hand like the water week. Loaded when the screen opens, on a
  range chip and on pull; a failing GPU sampling is shown as a banner.

- B6: attachments — the composer's "+" (Photos, Camera, File), up to four per message.
  Photos are resized on the phone (longer side 1536 px, JPEG 85; a photo picked as a file
  counts as one) and the model sees them; other files go to the agent's inbox (≤ 20 MB).
  Each one uploads as soon as it is picked (a chip with a thumbnail, a spinner, or the
  reason it failed – a tap retries); Send binds the uploads, and only over a live
  connection. Photos show in the chat as tiles, files as chips; a tap opens a photo full
  screen or a file's details, both with "Send again" (the server copies it; the model no
  longer sees earlier photos). After 14 days the server deletes them: "No longer
  available".

- B6: Share to Delve — photos, files and text shared from other apps open a screen with
  the composer already filled (design 17): the shared items as chips that upload at once,
  the text or link (with its title) in the field. It sends to a new chat by default
  (Thinking off, as elsewhere) or to an existing one; Send opens that chat. Up to four
  items; the rest are left out with a note. The Android side is a small method channel in
  `MainActivity.kt` (no plugin): the activity is `singleTask`, keeps the share intent until
  Dart takes it, and copies the shared content into the app's cache (files over 20 MB are
  not copied). Before pairing the share waits.

- Icon and signing — the design's "App icon" (F1a, "the D in two planes": a navy back plane
  behind a front D with a lavender → signal gradient, a light cursor in the counter, on a
  white tile; placed for the Pixel's circle, so the D is the same distance from the edge
  where it comes closest): adaptive launcher icon with a monochrome layer for themed
  icons, legacy PNGs, a white notification icon tinted with the signal blue, a dark
  launch window (`app_background`; the icon's own background is `ic_launcher_background`),
  and the mark next to "Delve" on the new chat (`DelveMark`, drawn from the same
  geometry). Release builds are signed with the key from `android/key.properties` when it
  is there (see Development); otherwise with the debug key.

- W3: watches — what the agent checks on a schedule for the user (listings, tickets),
  made and changed in a chat. More → Watches lists them with their state and new hits
  (design 21a); a watch shows its condition and filters, Pause / Resume / Run now, the
  hits with the judge's reason (on hold, now available) and the rejected listings
  collapsed (21b); a hit opens its link in the browser, a long press copies it. The
  Dashboard shows the newest hits (21d); a hit is a notification on its own "Watches"
  channel with Open link (21e), switched in Settings → Notifications ("Watch hits").
  New watch, Change in chat and Fix in chat open a new chat with a draft or with the
  watch hint and two examples (21g). The morning brief says when it was written late.

- T2a: the Terminal tab — SSH straight to the desktop's OpenSSH on port 2222 over the
  tailnet (the backend is not on the path), into a tmux session that also opens on the
  desktop (`tmux attach -t delve-1`). The bottom navigation is now Chats · Terminal ·
  Dashboard · More; Approvals opens from the Chats header (with the waiting count; a warn
  dot on Chats). Setup (22d/22e): the phone's own ed25519 key (secure storage) as one
  `authorized_keys` line restricted to the tailnet, host / user / port from the paired
  server, the desktop's host key in groups of four to compare, then pinned. The session
  (22a): a tab, the extra key row with sticky Ctrl / Alt, the state line (22c: connecting,
  reconnecting with backoff, disconnected, host key changed — no retry). It comes back by
  itself after the phone cut the network in the background, the keyboard returns, and the
  pty is resized once the keyboard has settled. A fingerprint unlocks the tab after
  15 minutes without input (22f). Settings → Terminal (22h): host & port, font size, the
  key line, a new key, the trusted host key and Forget.

- T2b: selection on the terminal (22j3). The view itself takes no touch; one layer reads
  them all: a drag scrolls (wheel steps for tmux), a tap brings the keyboard (and clicks
  for tmux), a long press selects the word under the finger without either. Two handles
  move the ends cell by cell; the toolbar has Copy and Send to chat (the Share to Delve
  chat picker, the selection as a code block with the cursor above it). A key or a tap
  ends the selection; scrolling keeps it, on the lines it is on — partly scrolled out it
  is cut at the pane's edge, scrolled out entirely it waits, and Copy takes all of it. It
  is drawn reversed (each cell in its text colour, the text in the background colour), as
  in Termux. xterm 4.0.0 detached the lines a scroll region moved (a selection on them was
  gone): the tmux view adopts the lines on screen again after every write and resize, and
  keeps the lines that scroll out at the top and the bottom, so they come back as the same
  lines.
  Scrolling up puts tmux in copy mode, where keys are commands: the app sees it by tmux's
  position indicator, draws the shell's cursor where the prompt went (not tmux's), and a
  key typed then is sent after a `q`, so it goes to the shell. Tab is the first extra key.
  A wheel step is one line in the app's tmux sessions: the pty command marks the session
  (`@delve`) and binds the wheel keys of the root and copy-mode tables to scroll one line
  there (the first step enters copy mode and scrolls too); the desktop's other sessions
  keep tmux's 5 lines. A line of drag is one step, so the text follows the finger; a fling
  stops below 4 lines a second instead of creeping on.
  The app's sessions have no tmux status line (`status off`; the tab bar names the
  session), and the cursor is drawn over the view, from the cell's top to as far below the
  middle of the capitals: xterm's filled the cell, so it sat low beside the text.
  The extra row has a second page, swiped to (Home End PgUp PgDn F1 F2 F3 F5 F10 Ins Del
  ⌫; two dots while swiping; it keeps its page). PgUp and PgDn page through tmux's copy mode
  after a scroll instead of leaving it. Two fingers pinch the font size, 9–20 sp in whole
  steps, with a chip of the size and the new columns × rows for a second. Bold text is
  JetBrains Mono 700. Rows whose edge cells are coloured (htop's bars) reach the screen's
  edges. Leaving copy mode with a key keeps the lines tmux has in its history (N110).

- T3: tabs, one tmux session each, each with its own SSH connection (22a). `+` opens a
  new session, `delve-N` with the smallest N not used by a tab or a session on the
  desktop; the app's sessions are made with a 10 000-line history (tmux sets a pane's
  history when the pane is made, so the session is made detached, the option set, and its
  first window replaced; then it is attached). Only the tab in front and the one left last
  stay connected, the last one for a minute; the others connect when they come to the
  front. A long press on a tab opens its menu (Rename, Close tab, Kill session…), a long
  press and a drag moves it; the tabs and their order are kept. Closing a tab only
  detaches: the session keeps running on the desktop. ⋯ → Sessions on archlinux (22g1)
  lists every tmux session there — open here as a tab, attached on the desktop or
  detached, its windows and age — opens one as a tab, renames it or kills it after asking
  (22g2); the list, rename and kill run over a connected tab, or a connection of their own
  that only trusts the pinned host key. A session started on the desktop is attached as it
  is: its status line stays and a wheel step is tmux's 5 lines (a drag follows it). With
  every tab closed the terminal offers a new session or the list.
- T4: Settings → Terminal → Keep connected in background (off by default). On, the tab
  in front stays connected while Delve is away: a foreground service with a partial wake
  lock (TerminalKeepService.kt, `specialUse`) runs while that tab is connected or
  connecting, its notification on a channel of the lowest importance (silent, no
  status-bar icon, swipeable); the connection is probed every 30 s while away, which also
  keeps the Tailscale tunnel awake (after a long sleep it took 7–17 s to come back, and a
  fresh connection had to wait for it), and a drop reconnects in the background too. Only
  the tab in front is kept; the one left last is parked. Turning it on asks Android once
  for the battery-optimization exemption (Settings shows a warning while it is missing).
  A reconnect now tries a new TCP connection every half second for up to 20 s – the first
  one through wins – and its first try shows "Reconnecting…" without a countdown.
- A connection trace for slow reconnects after a long time away. The
  terminal keeps the last 400 timed lines – the app going away and coming back, network
  changes (wifi, mobile, vpn), each attempt's steps (name lookup, TCP, host key, sign-in,
  session, first output), probes, drops and retries – with no keystrokes or output; ⋯ →
  Copy connection trace puts them on the clipboard, and each also goes to the log
  (`adb logcat -s flutter`). The dialer now looks the name up on its own (IPv4 first),
  then connects to the address.
- DA1: the desktop's clipboard — two buttons on the Dashboard (under the connection pill,
  once the terminal is set up) and More → Clipboard: "To desktop" puts this phone's
  clipboard text on the desktop's, "From desktop" brings the desktop's here. Text only, and
  only on a tap in either direction (the desktop's clipboard may hold a password). It runs
  `wl-copy` / `wl-paste` over the terminal's SSH connection — a connected tab, or a
  connection of its own that trusts only the pinned host key — so the backend is not in the
  path and nothing is installed on the desktop beyond `wl-clipboard`. An SSH command gets
  no `WAYLAND_DISPLAY`: the command finds the session's socket in `XDG_RUNTIME_DIR`. The
  text travels to the desktop inside the command (base64), hence at most 64 KB; 256 KB
  the other way. Not behind the terminal's fingerprint lock. More → Clipboard shows the
  text that went last (kept in memory only).
- DA2b: notification mirroring, phone to desktop — More → Mirroring. A notification
  listener on the Android side (`NotificationMirrorService`) sends the notifications of
  the apps chosen on that page to the backend (`POST /api/v1/mirror/phone`, API 11), which
  hands them to the desktop agent (delve-infra `bin/delve-desk`); the desktop shows them,
  replaces one when its key posts again and closes it when it leaves the phone's shade.
  Each post carries the app's launcher icon as a small PNG (`MirrorIcons.kt`, API 12),
  which the desktop shows beside the notification.
  Nothing is chosen at first: the list is built from the apps that have posted since the
  access was given. Never sent: ongoing notifications (players, "running in the
  background"), group summaries, Delve's own, and what Android hides from listeners
  (one-time codes arrive as "hidden content"). The listener works without the Flutter
  engine, so the filter, the settings and the request are Kotlin (`MirrorWire.kt`,
  `MirrorStore.kt`, `MirrorSender.kt`): events wait in memory only, a failed request is
  retried for a minute, then dropped. While mirroring is on the Android side keeps a copy
  of the server's address and the device token, sealed with an Android Keystore key;
  turning it off removes the copy, unpairing wipes everything there. The page shows the
  access, the listener, the desktop agent (`GET /api/v1/mirror`) and the last request.
  Installing: Play Protect blocks an APK from a file once it declares a notification
  listener — turn its scanning off for the install (Play Store → Play Protect → settings)
  and on again, or use `adb install`; the access switch of a sideloaded app is a
  "restricted setting" first (the page says how to allow it).
- P1b: the personal profile — More → About me. What the agent knows about its user
  lives on the desktop (`/var/lib/delve-persona`, delve-backend `delve.persona`); the page
  reads and edits it over `/api/v1/persona` (API 13): the core's sections (part of every
  agent chat), the topic files (read by the agent when a question needs one; a new file is
  named after its title), a switch per item for the General chats, and a look at what is
  sent. A change applies to the chats started after it. The phone keeps one thing of the
  profile: the part marked for the General chats (`general_text`), in the General chats'
  database (`persona_general`), because those chats work without the desktop; it is put
  before the system prompt of every General request, refreshed whenever the page loads or
  saves, and is not part of an export. Nothing else of the profile reaches a cloud model.
- N4a: a long press on a story – the News page and the Dashboard's News block – opens a
  small card by the row (`news_peek.dart`): the story's head, its Hungarian AI summary (or
  what its text is doing: nothing asked yet – Fetch text from the card –, on its way, here
  but not summarised yet, no text came – Try again), and under it the row's actions (More /
  Less like this, Hide the feed, Save, Copy link). Nothing in it marks the story read; a tap
  on its head opens the reading view, which does. A summary written from the feed's excerpt
  (no article came, backend API 24) says so (“AI summary · from the feed's excerpt”), and a
  text that is another publisher's article of the same story names it in the reader. On the
  desktop a right click keeps the menu.
- Code blocks of an answer (`lib/ui/chat/code_block.dart`): a head with the language
  (` ```bash ` – “code” without one) and a copy button (a tick for 2 s), the code under it,
  scrolled sideways when a line is long. In the desktop chat's selection area the code is a
  selection region of its own – the area does not reach into a sideways scroll, so a drag in
  a block selected nothing before – and Ctrl+C copies the selection; the head is never
  selected. The desktop composer keeps at least 16 from the panes beside it, however narrow
  the content pane is (`ReadingColumn.room`).
- Running commands (T6, backend API 25 – `kJobsRevision`; nothing of it with an older
  server): the commands of the desktop's terminals that the shell hook reports
  (delve-infra `shell/delve-term.zsh`). **The Dashboard** has a “Running” card while
  something runs (`lib/ui/widgets/jobs_ui.dart`, `lib/app/jobs.dart`; on the phone
  under the water level, on the desktop under the Machine card): the command (mono; “A command” when its text
  stayed on the desktop), where it runs (the tmux session, else the terminal and its tty,
  and the directory), the run time counting, and – when the command reports it with
  `delve-progress` – a bar, “37 / 120”, the time left and its note. The list is read over
  REST (`GET /jobs`) on `jobs.updated`, once a minute and with the Dashboard's refresh;
  nothing is stored. **The phone** is told when a command that ran long enough ends (push
  kind `terminal`, the “Terminal” channel, default importance): “✓ Finished in 2:14” /
  “✗ Exit 1 after 2:14”, the command, where it ran. Shown in the foreground too, except
  when the Terminal is on screen, unlocked, with that session's tab in front; a tap opens
  the Terminal and brings the session's tab forward when one is open. The desktop app
  never gets this push (the backend sends it to phones only). **Settings → Notifications**:
  “Finished commands” (this phone, `notify.terminal`), and the server's three settings for
  every device – notify after (10 s – 10 min), the command's text in the notification, and
  after how long a running command is listed.
- The machine's own state (C1, backend API 26 – `kMachineRevision`; nothing of it with an
  older server): the desktop's units, disks and the journal's errors, as the backend reads
  them through the helper and judges them (`ok`, `warn`, `alert`, `unknown` – the app only
  shows the verdicts). **The Dashboard** has a “Machine” card (`lib/ui/widgets/machine_ui.dart`,
  `lib/app/machine.dart`; under the Morning brief on the phone and on the desktop): the machine's
  verdict, “6 of 6 running · 1 failed”, how full the root file system is, the day's errors,
  and the disks that need attention without being in use. A tap opens **Machine**
  (`lib/ui/screens/machine_screen.dart`, also in More): *Services* – per systemd manager
  (System, Desktop user, Agent) the failed units nobody watches and the watched ones with
  systemd's word, since when and the restarts; *Disks* – the mounted file systems with
  their fill and why they need attention (btrfs with data, metadata, unallocated), then
  every drive, mounted or not, with its verdict and reasons, its SMART summary in a sheet;
  *Errors* – a day of the journal at err and worse by source, how often, when last and the
  last message. A unit's row opens the last 50 lines of its journal; the server gives them
  for watched and failed units only, so any other source of errors shows its last message
  whole and says so. The view is read over REST (`GET /machine`) on `machine.updated`,
  every five minutes and with the Dashboard's refresh; the Machine screen's refresh asks
  for a fresh reading (`?fresh=true`). Nothing is stored. On the desktop Machine is an area
  of the rail (between System and Observability, no Ctrl+digit; in the palette too) and
  the log, a source's message and a drive's SMART summary are dialogs. The morning brief's
  `machine` part is parsed (`BriefMachine`) but not shown: the card says the same.
- The timeline (C2, backend API 27 – `kTimelineRevision`; nothing of it with an older
  server): what happened on the machine, one row each – boots, the backend's starts,
  watched units that went down or came back, failed units, what an app asked of
  llama-server and who, failed runs, missed schedules, pacman transactions, the agent's
  cron incidents. The backend writes each row's title and subtitle, so a kind this build
  does not know still shows (with its category's icon). **Timeline**
  (`lib/ui/screens/timeline_screen.dart`, `lib/app/timeline.dart`; from the Timeline row
  of the Machine card and of the Machine screen's summary, and from More) lists them
  newest first, a card per day, with chips for
  one category (System, Llama, Runs, Packages, Incidents) and “Show older” for the next
  page (`GET /timeline?limit=&before=&category=`). A transaction's row opens its packages
  with their versions (`GET /timeline/{id}` – the list has only the counts), a failed
  run's row its chat. The first page is read again on `timeline.updated`; what was read
  of the older pages stays. While a transaction's packages are on their way the sheet
  shows a placeholder per package (the counts say how many), so it opens as tall as it
  stays. The Machine card on the Dashboard and the Machine screen's summary end with a
  row of their own under a hairline (`MachineTimelineRow` in a `FootedCard`), two lines
  and no icon: “Timeline” with a chevron (and “warning” or “alert” before it when the
  newest row is one), under it the newest row's title – in that colour then – and its time.
  It opens the Timeline, the rest of the card the Machine screen. On the desktop the
  Timeline is an area of the rail (under Machine, no Ctrl+digit; in the palette too, only
  with a server that has it) and the packages are a dialog. Nothing is stored.
- Alerts (C3, backend API 28 – `kAlertsRevision`; nothing of them with an older server):
  something wrong on the machine – a nearly full file system, btrfs errors, a mounted
  disk that needs attention, a watched unit down, a failed unit, llama-server or Hermes
  down, a hot GPU, an open cron incident, failing runs, failing pushes –, found by the
  backend's rules and said once until it is over. The **Alerts** card
  (`lib/ui/widgets/alerts_ui.dart`, `lib/app/alerts.dart`) exists only while an alert
  nobody acknowledged fires: on the phone first on the Dashboard, on the desktop across
  the page under Needs approval. A row is the backend's title in the colour of its
  severity, its subtitle and since when, and Acknowledge (`POST /alerts/{id}/ack`: the
  row leaves at once, the server removes its notification on every device; it is said
  again only when it gets worse). A tap opens where the alert points (`target`: the
  Machine screen, System, the Timeline, Settings). The list is read again on
  `alerts.updated` and every five minutes. The push `alert` shows on the **Alerts**
  channel (high importance), in the foreground too: the title, “warning” / “alert” /
  “Now an alert” with the subtitle, Acknowledge (in the background, from the lock screen
  too) and Open; `alert_resolved` removes it (on the desktop also while the window is in
  front). Settings → Notifications → Alerts (`notify.alerts`, on by default). There are
  no quiet hours. The Machine screen's **Active alerts** (`ActiveAlertsCard`; on the
  phone under the summary, on the desktop across the page) lists every alert firing
  now, the acknowledged ones too – dimmed, “acknowledged by pixel · 22:40”, without the
  button; a row pointing at the Machine screen itself opens nothing. The Timeline has an
  **Alerts** chip (`category=alerts`): `alert_firing` with the warning icon in its
  severity's colour, `alert_resolved` with a tick; a row opens where the alert points.
- Quick actions (C4, backend API 32 – `kActionsRevision`; nothing of them with an older
  server): **More → Actions** (`lib/ui/screens/actions_screen.dart`,
  `lib/app/actions.dart`, `lib/ui/widgets/actions_ui.dart`; on the desktop an area of the
  rail closing the machine's group, no Ctrl+digit) – what the app may ask the computer to
  do without the model, in three cards: the agent (Restart Hermes, Check for updates,
  Read the water level), the computer (Check the disks – SMART now –, Clean the package
  cache) and power (Reboot the computer). A row says what it did last (“17:05 · 2.3 GB
  freed”, “· started”, “· failed” in the warning colour), before the first time what it
  does; a spinner while it runs. A tap opens its sheet (a dialog on the desktop): what
  it does, what it would end (an active run: the server ends it – `force` –, queued runs
  wait), Run. The cache cleanup shows its dry run first (`GET /actions/pacman_cache`:
  “143 packages · 2.3 GB to free”; nothing to remove or pacman running: no Run). The
  reboot lists what stops (the run in progress, queued runs, the commands running in
  terminals, the tmux sessions), says that it cannot be woken from here, and is held:
  **Hold to reboot** fills for 1.5 s (`charge`, then `fire`), let go before and it
  empties. The answer is a snackbar (`confirm` / `reject`); a run that started after the
  sheet opened is said, not forced. The list is read again on `actions.updated`; More's
  tile says the one done last (“17:05 · cache cleaned”; a failed one in the warning
  colour). After a boot the push `system` / `boot` shows the backend's title and body on
  the **System** channel (one per computer) and opens the Timeline, where `action` and
  `boot_report` rows have their own icons. With API 32 More's System line has the CPU's
  temperature (else the hottest GPU's), the System screen's GPU card a CPU row, and the
  News line the day's must-reads (`must` of the sections). The Machine screen's log sheet
  is read again every 10 s while open and has Copy (N666).
- Waking the computer (W1, backend API 33 – `kWakeRevision`; phone only): while the
  socket is live the app asks the server which device wakes the computer (`GET /wake`:
  a Raspberry Pi on the same network, delve-infra D-69 – its tailnet address and its own
  key) and keeps it in secure storage (`lib/data/wake_store.dart`, `delve.wake.v1`,
  forgotten on unpair and when the server has none), because when the computer is off the
  server is too (`lib/app/wake.dart`, learnt from the app's root whether or not a page
  is opened). When the connection keeps failing, the **Connection log** and the top of
  **More** show “The computer doesn't answer.” · **Wake** (`lib/ui/widgets/wake_ui.dart`):
  the app asks the device itself (`POST <device>/api/v1/wake` with the device's key,
  never the server's token – a 401 there leaves the app paired), then says when it sent
  the wake-up (“Wake-up sent at 18:52 – the computer is starting …”, Again) until the
  computer answers; the device away too, a refused key or a failed send are said, with
  Retry. The boot report's push follows as after a reboot.
- The home-screen widget (W2d, Android, 1×1 – Components → Power components (39), “Power
  tile”): one tile whose label is the action – “On” on K1 when the computer is off (a tap
  wakes it), “Off” with the `ok` dot when it is on (a tap arms it: “Again · 4”, a second
  tap within 4 s powers it off, with `force` and “Stops a run” when a run is active),
  Starting (a ring and the time since), Shutting down, “No answer” (opens the Connection
  log), “Check” (the waking device does not answer), “Checking…”, “Wake failed” (opens
  More). Dart works the tile out (`lib/app/power_widget.dart`, the strip's `derivePower`)
  and saves it as one JSON value in home_widget's storage (`power.tile`); the native
  provider only draws it (`android/…/PowerWidget.kt`, `res/layout/widget_power_1x1.xml`).
  Who draws: the app's own state while it is in front (`powerWidgetSinkProvider`); a tap,
  as a workmanager task of its own (`delve.power.tap`, enqueued by `PowerWidgetTap.kt` with
  the tap's time; the worker keeps the process until Dart is done); workmanager's 15-minute
  check (`delve.power`) and,
  while it starts or shuts down, a check every 30 s (`delve.power.soon`); the power push
  (`system` / `power`: Shutting down at once) and the boot push. Away from the app the
  state comes from the waking device's probe and whether the server answers
  (`GET /actions`, which also says whether a run would end).
  The Machine card's Timeline row keeps its word and colour while the newest row's alert
  fires, any other warning or alert for 24 hours (`timelineRowSpeaks`, N702). The morning
  brief shows the alerts it was written with – “2 active alerts · GPU 1 is at 91 °C,
  / is 93.9 % full, +1” in the colour of the worst – instead of the first incident (its
  push: “2 active alerts · …”); its tile counts the incidents nobody acknowledged. On the
  desktop the status bar has a segment while alerts nobody acknowledged fire (“2 alerts”
  in the colour of the worst; it opens the Machine screen; in a compact window it gives
  way to the approvals).
- Projects in Chats (PR2a-1b; round 20, C1; the phone): the kind switch's third segment,
  Agent · General · Projects (324 × 40; Agent · Projects without a General key), lists
  the projects in place of the chats (`lib/ui/widgets/projects_ui.dart`), the last active
  one first, with the chats that are live now counted from the app's own list; the
  Archived button then lists the archived projects. The bar's button makes a project
  there (`add`; the icon rolls): New project (`projects_sheets.dart`) with a name, one
  line, a template and Local only. The templates are the app's (`ProjectTemplate` in
  `lib/app/projects.dart`): the kind its chats start as and an instruction; Research
  starts General chats, so its instruction is marked Cloud. The projects are kept in
  memory only (`projectsProvider`), read again on `projects.updated`, when the socket is
  back and when a chat of one goes live or ends. That the server has projects is
  remembered (`GeneralMetaKeys.projects`), so the segment is there before it answers.
- A project's page (PR2a-2; round 20, PP3; the phone; `/chats/p/<id>`,
  `lib/ui/screens/project_screen.dart`): it grows out of its row; under the bar the
  project's line and the size of its context, four tiles – Memory, Files, Timeline,
  Settings, the last three dim until their pages come – and its agent chats as in
  Chats, live first. `projectPageProvider` loads the project (`GET /projects/{id}`) and
  puts its newest chats into the app's own list, which the page shows them from. ⋮ has
  Edit (the New project sheet without the templates), Archive with Undo – Restore on an
  archived one – and Delete, which leaves its chats without a project. The ink button
  starts an Agent chat in the project: the first message carries `project_id`
  (`NewChatDraft.projectId` → `ChatActions.send` → the outbox), so a message written
  offline still lands there. In the list of all chats a project's chat has the project's
  name on its meta line.
- A project's memory (PR2b-1; round 20; the phone; `/chats/p/<id>/memory`,
  `lib/ui/screens/project_memory_screen.dart`): it grows out of the Memory tile. The size
  of the project's context, the suggestions in a card – folded; open, each has reject,
  edit and accept, and the head Accept all –, the entries by kind (Open, To do,
  Decisions, Preferences, Facts; the newest number first) and the closed ones, folded,
  with Reopen. A suggestion that closes an entry names it; accepted, it is not an entry
  itself. A tap opens an entry (`memory_sheets.dart`): text, kind, Cloud, delete, Close…
  with a note (`memoryCloses`: what is done with once). The ink button adds one, and in a
  project's chat a long press on a message has Add to project memory
  (`MessageMenuScope.onRemember`). Server first: the sheets stay until the server has the
  change, the page follows `projectPageProvider`. What changed since the last answer
  moves (`MemoryMotion`, `MemoryLight`), also when another device or the agent changed it.
- Projects and handoffs, the data (PR2a-1a, backend API 36 – 39 – `kProjectsRevision`,
  `kHandoffsRevision`; the pages come with PR2a-1b and after): the wire shapes
  (`lib/api/models/projects.dart`, `handoffs.dart`), every route of `/projects…` and
  `/handoffs…` in `DelveApi`, the events `projects.updated` and `handoffs.updated`
  (`SyncEngine.projectsUpdates`, `handoffsUpdates` – nothing of them is stored: the
  server has the projects), a chat's `projectId` and `handoffId` (kept with the chat,
  schema 7: `conversations.project_id`, `handoff_id`; the same two on `outbox`, for the
  message that makes a chat in a project or from a handoff), and `chat.send`'s
  `project_id` and `handoff_id`. A change sends only what is set (`ProjectIn.body()`,
  with `clear` for what goes as null).
- Notes, the data (J3, backend API 35 – `kNotesRevision`; the pages come with J4–J6):
  the notes live in a database of their own (`lib/notes/`, `delve_notes`), so the phone
  works with them without the computer, and unpairing leaves them alone. The default
  folder (`kDefaultNoteFolderId`, “Notes”) is there from the start. Every local write
  (`NotesRepository`: notes, folders, the Trash, gone for good) marks what it changed as
  pending – a bitmask per row (`NoteFields`, `FolderFields`) – and counts the row's
  writes (`edits`). The sync (`NotesSync`) downloads what changed after the cursor
  (`GET /notes/changes`; everything at once the first time and on `reset`, when rows not
  in it and not pending go), uploads the pending rows (`POST /notes/changes`, at most 200
  + 200, a note with the server's body revision its body started from), merges the
  answer (a row written to meanwhile keeps what changed here; a conflict copy comes in
  as a note of its own) and downloads once more so the cursor passes it. A download onto
  a pending row takes only the fields not changed here, so a pin set here does not
  overwrite the agent's tick, and an unchanged body never makes a conflict copy. It
  runs while the socket is up – when it comes up, on `notes.updated`, when the app comes
  back and 2 s after a local write (`NotesSyncController`, main app only); another
  server means everything is pending again there. The assistant never opens the database
  (2499.): it leaves notes in `notes-inbox/<id>.json` (J6), which the app takes in at the
  start and on coming back, and reads the folder pills from `notes-folders.json`, which
  the app writes whenever the folders or their use change. Each sync that changed
  something is a line in the **Connection log** (“↓3 ↑1 · 12 notes”; a failure once
  until one works), and **Settings → Notes** says how many, what waits and when they
  last synced. The power strip says how long the computer has been on (“On · 3 h
  12 min”, `/system` `host.booted_at`, asked once it answers – N1115).
- Notes, the list (J4a, design “38 Notes”, N1): **More → Notes** – a full-width tile
  under the power strip (“24 notes · 3 open tasks”: a checklist folder's tasks not done
  and a notes folder's unchecked items; with nothing open the last changed note's name)
  that grows into the page. Under the bar the search (local and accent-insensitive:
  “halo” finds “háló” and “halogén”; the title, the body and the folder's name; the hits
  marked; in a folder an **All folders** chip beside the count) and the folder chips
  (All · the folders · `+`, straight to **New folder**: a name and a type, Notes or
  Checklist). The notes stand in a two-column staggered grid of outlined cards (the
  title, nine lines of text, the open items with their boxes and “+ 2 checked”, a
  pinned card's pin, the agent's mark when it changed the note last) – “Pinned” first,
  then “Others”, in the hand-made order (J8b: one order for All and the folders – a new
  note on top, an edit moves nothing; the order is `position`, synced; a note made
  elsewhere – the agent, an older app – gets its place on top when the page sees it, and
  at the start the order stood as the lists did, the newest change first, a checklist
  folder's tasks the newest made first; a place written alone moves the note's time on
  by a second, not to now); each card goes to the shorter column
  (`NotesMasonry`, all laid out, so the two grids in one list never jump). The ink
  new-note button grows a new note (made with its first letter, in the chip's folder; one
  left empty is not kept) and a card grows into its note; the editor is plain text for
  now (title, body, pin; written 0.5 s after the last key and on the way out – the J5a
  block editor replaces it). A pull syncs with the computer. The values are the DS's
  (`DelveNotes`, `delve_tokens.json → notes`, checked by the theme test).
- Notes in order (J4b): the Notes bar's ⋮ – **Folders** (the manager: one card of rows,
  the handle reorders them – the default folder too – and the chips follow; ⋮ per row:
  Rename, Change to Checklist / Notes, Delete – a deleted folder's notes go to the
  default one, which can be renamed but not deleted), **Trash** (the cards dimmed with
  their days left; a tap: Restore or Delete for good; **Empty** asks first) and
  **Select** (also from a card's menu): the bar turns into × · “3 selected”
  · Pin · Move · Delete · ⋮ (Select all, Duplicate); Delete and Move say so with an
  Undo; Back ends it. **Move to** is a sheet of the folders (the current one checked)
  with New folder at its end. A **Checklist folder** shows its notes as tasks (a round
  check, a task's own items as “2/5”): a tick rests 400 ms, then the task travels in
  one motion on the snappy spring – to the top of “Done · N” when it is open, into the
  row (shrinking, fading) when it is closed – while the cards it leaves glide together
  (the grid glides whenever it changes, but not while a search narrows it); unticked
  in Done it travels back up to its place (a tap on the row opens Done); there the
  new-note button opens the quick-add row – it grows out of the button (its ink disc
  turning into the row's outline on the container's spring, the cards making room;
  J5b) – Enter adds a task (it drops in under the row) and stays open, an empty
  Enter or Back closes it. A tick pops the check and draws the strike left → right. The open tasks go in the hand-made order (new ones on top), so a tick or an
  untick never moves a task (an unticked one comes back to its own place); in All a
  ticked card keeps its place while the page is open. The quick-add row stands as far
  under the chips as the cards (12 dp; the DS has 6).
- The Notes page's gestures (J5b-3): a **long press on a card** lifts it and docks its
  menu over it (M2 · B, `lib/ui/widgets/note_press.dart`, as a chat message's: the
  charge from 100 ms, the card giving toward 0.955, at 450 ms `fire` – `surface-2` under
  it, `elevation-1`, 1.02 – and the menu 8 dp above it, else below, at the card's outer
  edge): **Move to…** · **Pin** / Unpin · **Duplicate** · **Select** (Select mode with
  that card) · **Delete** (with an Undo). In Select mode a long press toggles, as a tap
  does. A **sideways swipe** on the notes goes to the next or the previous chip
  (`lib/ui/widgets/folder_pages.dart`): the page follows the finger with the
  neighbouring folder's page coming in beside it (16 dp apart); let go past a third of
  the width, or flung, it goes over on the snappy spring (`segment`), otherwise it
  springs back; past All or the last folder a rubber band (`edge` once). Not under the
  chips or the search, not from the screen's back-gesture edges, not while searching,
  in Select mode or with the quick-add row open. The chips' selection is one **fill**
  that swims from chip to chip on the bouncy spring (`accent-container`, its place and
  width between the two chips it is on; each chip's outline and colours follow it, as
  the bottom bar's capsule) – it follows the finger during a swipe and swims for a tap
  too; the chip row scrolls to keep the chosen chip in view. A **tap on a chip** (J8a)
  runs the pages over as a swipe does, on the same snappy spring and in the time one
  page takes however far the chip is: every folder's page between passes on the way
  (`FolderPages` builds only the pages in view), and past the chosen page they go no
  farther than a one-page run would; a second tap on the way goes on from where they
  stand, a swipe can take them again once they are within a page. At once while
  searching, in Select mode and on the desktop (the Workbench's chips). Reduced
  motion: nothing follows the finger, the page and the fill change at once; the
  haptics stay.
- **Dragging a card** (J8b-1b, phone): lifted (the menu docked), a move of 10 dp drags it –
  the menu goes (`pickUp`), the card follows the finger lifted (1.02, `surface-2` under it,
  `elevation-1`; `NoteDragLayer`; the finger routed past the gesture arena, so it keeps
  going whatever the grid rebuilds), its place stays empty. In its own grid the card goes
  to the place nearest its middle – of every place it can have there, the other cards
  keeping their order (the masonry puts each in the shortest column) – once that place is
  12 dp nearer than where it stands, and the cards glide to make room (`segment` 0.4); the
  places do not change as it moves, so nothing goes back and forth (J8b-2-fix2; fix4 tried
  only the place of the card under the middle – the cards shook before it, and a place in
  the finger's own column could be out of reach). Its middle onto a card of the other grid:
  it goes in before it – onto a pinned card it is pinned, out of Pinned it is unpinned.
  With no pinned card a dashed “Drop here to pin” zone floats over the top of the
  list in the search field's box (clear of the chips) while it is dragged (no other card:
  “Drop here to unpin”; N1170) – one that opened under the finger takes the card only once
  the finger has left it. Near the list's
  top or bottom edge (64 dp) the list scrolls, up to 900 dp/s. Let go (`drop`): the card
  glides into its place on the snappy spring and `reorderNote` writes only its place (a
  drop where it began writes nothing); the page keeps the order until the notes stand so
  (at most 3 s). A Checklist folder's open tasks drag too, Done does not; not while
  searching, in Select mode or on the desktop.
- **Onto a folder's chip** (J8b-2, phone): while a card is dragged the list's top (search,
  chips) stands over the list – the same widgets moved out of it (a gap as high stays),
  coming down from where the list has it on the snappy spring, on the page's colour with
  a short fade under it once cards are under it; the list scrolls under it, its top edge
  under the chips. An edge scrolls only once the finger came into it – from the other side
  or 16 dp on towards it: a card lifted near the top does not scroll the list by itself. The finger in the chips' band (12 dp over and under them) on a folder's
  chip – not All, not the page's folder, not the note's own – picks it (`segment` each new
  one): over it a copy of the chip 1.2×, filled, lifted 2 dp (`elevation-1`), above that a
  “→ Lola” pill (`surface-3`, 28 high), and the card goes down to 0.6 round the finger; at
  the ends of the row (40 dp) the chip row scrolls, up to 600 dp/s; in the band no card
  moves. Let go there: the card flies into the chip (180 ms, down to 0.1, fading over the
  last 60 %), `moveNoteTo` writes the folder and the top of the hand-made order in one
  edit, the page stays, “Moved to Lola · Undo” – the Undo gives the note its folder and
  its place back. Then the list's top slides back into the list.
- A note out of its card (J5b-4, DS 38 (a)): the container (as a More tile's) and,
  above it, the texts the card and the editor share fly between them – the title, the
  text (into the editor's first text) and the first open items with their boxes
  (`ContainerText` in `lib/theme/delve_container.dart`, by slot: `note.title`,
  `note.text`, `note.item.N`). Each starts as the card's face with the card's line
  breaks, grows to the editor's size, and over the last 30 % gives way to the editor's
  face in its own lines; both sides hide meanwhile. The editor shows a note opened from
  its card from the first frame (from the list; the database follows it). The new-note
  button is gone by 30 % of the way. Back – by the button or the gesture – the texts
  fly into the card (its new place if the list moved it). The card gives with the way
  back, so the note closes into it at 0.96 of its size (the texts land there too), and
  once the note has landed the card grows back on the bouncy spring
  (`ContainerLanding`, N1141; no haptic). A text under an item flies from its own lines
  of the card's text to its own block (N1150: the card's paragraph has parts, each
  flying by its own slot – `note.text.1`, `note.text.2` … – from its own lines; the
  first part to the first text).
- The More tiles land as the cards do (J5b-5, N1141): the page closes into its tile at
  0.96 of the tile's size, and the tile grows back on the bouncy spring (no haptic).
- A deleted note's card leaves as a row does (N1144, DS 38): `whoosh`, the card slides
  out to the left by its width and fades (200 ms, `easeInCubic` – the rows' first 45 %),
  then the note goes to the Trash and the grid closes up (its glide); from the card's
  menu and from Select mode. Reduced motion: it goes at once.
- The round ink buttons click (N1147): the bottom bar's companion (New chat, Upload) and
  the Notes page's new-note button play `press` (click 0.6; tunable in Settings →
  Haptics like every recipe).
- The note editor (J5a, `NoteBlocksEditor`): the body as blocks – text and checklist
  items (`lib/notes/note_blocks.dart` reads and writes the Markdown subset: the open part
  in order, then the checked items). Enter in an item makes the next one, Enter in an
  empty item turns it into text; Backspace at the start of an item turns it into text
  joined to the text above (every field starts with a zero-width mark, so a Backspace
  at its start is seen on every keyboard). A tap on a box checks the item (the box
  pops, the strike draws left → right): it rests 400 ms, then travels under “N
  checked” – its row closes up, it flies to the top of the checked ones when they are
  open, into the row when closed (the newest first); taken back it flies to the end of
  the open part (`lib/ui/widgets/note_flight.dart`: the shared flight and strike; J5b);
  a long press on a
  box drags the item; when the drop leaves two texts side by side, the room between
  them closes on the snappy spring, then they are one (N1142). The bar has the folder pill (Move to), pin and ⋮ (Pin, Move to…,
  Duplicate, Delete – back to the list with an Undo); while the keyboard is up a bar
  rides it: ☐ (the caret's line ↔ an item), folder, ⋯, hide. A block keeps its field
  (a `GlobalKey`) when it turns from an item into text or back, so the caret, the focus
  and the keyboard stay with it. A conflict copy says so over its title (naming the
  other note only while one in its folder still has the copy's first title); a note that
  changes elsewhere while nothing is typed here is followed.
- The server's `/meta` (N1134, `lib/app/meta_refresh.dart`, kept by `SyncLifecycle`): asked
  at the start, again whenever the socket comes up (a restarted server may bring a new
  revision), on coming back while it is missing, and after a failure while the socket is
  up (3 s, 10 s, 30 s, then every minute); one request at a time. Without it every part
  bound to a revision stays away (More's Machine, Timeline, Actions, the strip's time
  on, Off, the notes' sync).

- V1a: the assistant — Delve as the phone's **default digital assistant** (Settings →
  Apps → Default apps → Digital assistant app → Delve; holding the power button calls
  it). The surface (design “28 Assistant – Pill”) opens over the app on screen: a 50 %
  scrim, and at the bottom the pill – “+” (the attachment sheet), the field (“Ask the
  agent…”), Thinking (off) and one accent disc that is the microphone while the field is
  empty, Send with text and Stop while a run goes. It opens once the window shows its
  first frame (620 ms, `lib/assist/assist_opening.dart`; Ákos, 12-04): a grey disc –
  the pill's height and colour – grows out of the right edge where the power button is
  (890 / 2992 of the screen's long side; it turns with the screen), a third of it on
  the screen, after 140 ms jumps out of it on a gentle arc to the pill's left end
  (220 ms, so that the eye still follows it), comes in with speed and is caught by a quick
  spring (14 dp past, back, ~4 dp the other way); the pill
  opens out of it rightwards, the microphone's disc comes at its right end, then the
  contents and the chips; the scrim spreads from the button with the disc behind a soft
  front; a touch ends the motion. It closes as before, into the microphone. Settings →
  Assistant shows the last opening's times (`OpeningTimes.kt`: the system's call, the
  first frame, the parts of the phone's buzz) – to set the jump to the buzz. The
  keyboard comes only with a tap on the field.
  Each call is a new Agent chat: the question, the steps one line each, an approval as
  the chat's card, the answer with model · context and Copy grow in one card above the
  pill, up to 65 % of the screen (its frame follows the text, its top edge and the text
  rise together); then the card scrolls and a handle extends it to the top – the
  handle stays while it is extended, even when all of it fits there, and brings it
  back to 65 %. **Continue
  in Delve** (a chip from the first question on) opens the chat in the app. A tap on the
  scrim, back or a swipe down closes it and a run goes on. While llama-server is
  stopped the question waits with Start llama-server; without a connection (after 2 s)
  a note and a disabled pill; unpaired, one card that opens the app. Android side:
  `AssistService.kt` (`DelveInteractionService`, a session that starts
  `AssistActivity` at once, a recognizer stub that answers busy),
  `AssistActivity.kt` (translucent `FlutterActivity`, its own engine with `--assist`,
  no window animations – `FLAG_ACTIVITY_NO_ANIMATION` on the way in; channel
  `hu.csakos.delve/assist`), and `MainActivity`'s `delve/launch` channel for the chat
  to open. Dart: `lib/assist/` (an in-memory
  database like Quick ask), values in `lib/theme/delve_assistant.dart`.

- V1b: the assistant sees the screen. The call keeps what the system hands over (in
  memory, dropped with the call): the text of the app on screen – only what is inside
  the window, by its parents' offsets, scrolls and transformations (the launcher keeps
  every home page in the tree), passwords and blocked nodes left out, at most 6000
  characters –, the app's name, the page's address only when the web domains on the
  screen confirm it (a browser's address can be the last page), and the screenshot at
  1024 px. A **Screen chip** at the left of the chip row (“Screen · Firefox”) attaches it
  with a tap; nothing leaves the phone before. Attached, screen.md (app, page, time, the
  text) and screen.jpg upload at once and go first with the question; its menu (the
  chevron or a long press) is Text only / Text and screenshot, the second off for a
  model that cannot read images. Greyed when a switch is off or the app gives nothing
  (a secure window). Sent once: the chip goes and the question's bubble shows the
  screen's tag; a follow-up does not send it again. Send lets the keyboard go down, so
  the answer gets the room. **Settings → Assistant** (the phone): whether Delve is the
  default assistant and a button to the system's page; Voice (Listen when opened, Send
  what I said, Read answers aloud – the last one waits for V3c); Screen (Let Delve see the screen;
  When attached, send: Text and screenshot / Text only). Android side: `ScreenText.kt`,
  `ScreenCapture.kt` (the session's part), `AssistPrefs.kt` (the switches, read by the
  session; `MainActivity`'s `hu.csakos.delve/assistant` channel), and the activity's
  "screen" call.

- V2b: the screen goes as the message's context (API 29, `kScreenContextRevision`):
  `chat.send` `context` (`message_context`: the app, the page, the text, the time with
  its offset) – the run gets the text before the question, without a tool step. Only
  the screenshot is a file; Text only uploads nothing. With an older server the
  assistant still sends screen.md (V1b), and a screen.md uploaded before the revision
  was known is left out. Kept with the message (schema 6: `messages.context`,
  `outbox.context`): every chat shows a tag above the question's bubble (“Screen ·
  Firefox · hardverapro.hu”), a tap shows what went – the app, the page, the time, the
  text (selectable, Copy) – as a sheet, on the desktop a dialog.

- V3a: the assistant listens (API 30, `kSttRevision`). The microphone on the pill's
  disc records 16 kHz mono into memory (`VoiceRecorder.kt`: `AudioRecord`, the voice
  recognition source, other apps' sound paused meanwhile; asked for at the first tap –
  RECORD_AUDIO); the pill shows **Listening…**, bars that follow the level every 60 ms
  and the time, the disc is Stop. The question ends by itself after ~1.2 s of silence
  once speech was heard (`lib/voice/silence.dart`: the room's noise followed down at
  once and up slowly), by Stop, or at `/meta`'s `stt_max_s` (60 s); nothing heard in
  6 s gives up. The voice breathes in as it starts (`listenOn`) and out when it stops
  by itself (`listenOff`; Stop by hand says nothing – H4b). Then
  **Transcribing…** (the bars fall flat, the disc inert): the recording goes as WAV to
  `POST /stt` – the computer's Parakeet, the server's corrections –, and the text comes
  back **Recognised**: it is sent after 1 s, with the screen when attached, unless Undo
  or a tap on it keeps it in the field (Send what I said off: always the field).
  Listen when opened starts listening once the pill has opened when the microphone is
  allowed already. Failures: the recognizer not running (503), the server unreachable
  or a failed recognition keep the recording for **Retry** while the surface is up; a
  blocked microphone offers the app's settings; nothing heard, a refused recording or
  an older server say so for a moment. Nothing is written anywhere: the recording is
  dropped once the text is back, or with the surface. Dart: `lib/voice/` (the channel
  `hu.csakos.delve/voice`, the silence detector, WAV, `VoiceTake`), shared with the
  chat composer's microphone to come (V3b).

- V3c: the assistant reads answers aloud (API 31, `kTtsRevision`). The answer to a
  spoken question (from the microphone, edited or not) is read by itself once its run
  has finished – the run's final answer, once – when Settings → Assistant → Read
  answers aloud is on; the meta line's `volume_up` reads any finished answer (Stop
  reading while it reads). `POST /tts/prepare` cuts the answer up the way the voice
  reads it (numbers, units, dates written out; a code block or a table one sentence;
  ~1500 characters, then “the rest is on the screen”), `POST /tts` speaks one segment
  as WAV (24 kHz) – the next one is fetched while one plays, and the segments play
  without a gap through one `AudioTrack` (`SpeechChannel.kt`, the channel
  `hu.csakos.delve/speech`; other apps' sound ducks meanwhile). When the computer
  cannot speak (`/meta`'s `tts` false, `tts_busy`, `tts_unavailable`, no answer – at
  the start or halfway) the phone's own Hungarian voice (`TextToSpeech`) reads the
  rest, after what was already sent has been heard; a server older than API 31 gets
  the answer cut up by the app (`lib/voice/speech_text.dart`). While it reads, the
  meta line's button is **Stop reading** (no row under the answer – the 28P-i row was
  taken out on 12-04); that button, the microphone (it then listens), a new question
  and closing the surface silence it; typing does not. With Read answers aloud on, the recording already asks the
  computer to load its voice (`/stt?speak=1`), so it is ready when the run ends.

- J6a: **hold Send** in the assistant to save the text as a note (DS 38 (e) – (g),
  `lib/assist/assist_note_save.dart`). Only while the disc shows Send and nothing is
  attached: from 100 ms it gives toward 0.96 (`charge`), at 450 ms (`fire`) it rolls on
  to the note glyph and the folders' pills come out of it over the pill – one column
  right-aligned to the disc, the default folder nearest, then by last use, at most six
  (the main app's `notes-folders.json`; without it the server's folders, or the default
  one alone), 30 ms apart on the bouncy spring. The pill under the finger lifts and
  turns ink (`segment`). Let go on a pill: saved there; on the disc: in the default
  folder; anywhere else: cancelled (the pills fall back, the text stays). In a checklist
  folder the text is a task (its first line the title). Saved, the note goes to the
  mailbox (`notes-inbox/<id>.json`, which the main app takes in) – `confirm`, the field
  empties and its text flies into the pill (N1152: shrinking to 0.6, fading, 180 ms; the
  pill stays lit meanwhile), then the pills go back and a card in a row of its own above
  the chips (J6b: as wide as the pill) says “Saved to …” with **Open** (the app opens
  the note's page; it takes the mailbox in first) and **Undo** (the text back in the
  field) for 4 s; once that has passed (or the surface closes), with the socket up, the
  server gets it too (`POST /api/v1/notes`) and the mailbox file says so. With no
  connection the field still takes text: a tap on Send shakes the disc (`reject`) and
  says “The computer is off – hold Send to save it as a note”; holding works.

With A6 the MVP is complete; B1 adds notifications, B2 the dashboard, B3 the system view,
B4 schedules and the morning brief, B5 observability, B6 attachments and the share
target, W3 the watches, T2a–T3 the terminal. (The home-screen widget, planned in B7 and
dropped then, came with W2d.)
Requires a server with API revision 13 or newer (the personal profile); the
terminal needs sshd on 2222 (delve-infra, installation step 19).

## Stack

| Concern | Choice |
|---|---|
| Flutter | **3.41.9** (Dart 3.11), pinned in CI |
| State | Riverpod 3 (no code generation) |
| Models | freezed + json_serializable, snake_case on the wire |
| Local data | drift — the single source of truth for the UI |
| Navigation | go_router, `StatefulShellRoute` for the bottom navigation |
| Network | dio (REST), web_socket_channel (events) |
| Secrets | flutter_secure_storage (device token) |
| Icons | Material Symbols Rounded (`material_symbols_icons`) |
| Markdown | flutter_markdown_plus |
| Push | firebase_messaging (data messages), flutter_local_notifications |
| Links | url_launcher (a watch's hits open in the browser) |
| Terminal | dartssh2 (SSH), xterm (the view), pinenacl (ed25519), local_auth (the lock) |
| Fonts | Jost, Inter, JetBrains Mono — bundled, SIL OFL 1.1 |

Data flow: WebSocket events and REST loads are written to the drift database; screens only
watch database queries. The text of a run that is still streaming is the one exception: it
is held in memory and overlaid on the stored message until the run finishes.

## Layout

```
lib/
  main.dart, app/            app widget, router, providers
  theme/                     design tokens: colours, text styles, spacing, ThemeData;
                             the shared springs and when one lands (delve_motion.dart);
                             Android's page transition, which follows the back gesture
                             and keeps its shape as one starts and ends
                             (delve_page_transition.dart); a page opened from a More
                             tile, a file's icon tile, a chat's card or row or
                             New watch grows out of it and goes back into it, its
                             title flying to the page's bar, a file's icon growing
                             with it (delve_container.dart)
  api/models/                conversation, message, run, approval, tool step, server info
  api/events.dart            WebSocket frames → sealed ServerEvent / ConnectionFrame
  api/protocol.dart          REST routes, client frames, minimum API revision
  api/rest_client.dart       REST client (dio); api_error.dart maps every failure
  app/session.dart           paired / unpaired / server-too-old, credentials, 401 handling
  app/pairing*.dart          pairing flow, URL and code checks
  app/chat_list.dart         conversation list: database query, paging, archive
  app/chat.dart              one chat: database query, ChatActions (send, stop, open)
  app/dashboard.dart         water readings from the cards, the week, REST reload
  app/system.dart            the system view in memory: REST, system.updated, stop/start
  app/schedules.dart         the schedule list in memory: REST, schedule.* events
  app/cron_preset.dart       cron ↔ daily times / weekdays at a time / plain cron
  app/watches.dart           the watches and their items in memory: REST, watch.* events
  terminal/                  the phone key and pins (secrets), the SSH link (dartssh2), the
                             connection with reconnects, sticky Ctrl/Alt, the lock, the
                             tabs (terminal_tabs.dart: saved tabs, the tmux session list
                             and commands), the service (one per app) and its providers,
                             the connection trace (terminal_trace.dart)
  terminal/desktop_clipboard.dart  the desktop's clipboard over that connection: the two
                             commands, their failures, the two transfers (ClipboardSync)
  assist/                    the assistant over another app (V): the surface and its
                             motion, the pill, the answer card, the activity's channel,
                             the Screen chip and screen.md (V1b), Settings → Assistant's
                             channel; its haptics (H4b: the disc's roll, the voice,
                             send, Stop, a run's end, the pull down, the Screen chip)
                             and the chat's long press on its questions and answers;
                             holding Send to save a note (J6: assist_note_save.dart)
  voice/                     the microphone (V3): its channel (voice_input.dart), the
                             end of a spoken question by silence (silence.dart), WAV,
                             one take from the microphone to the text (voice_take.dart);
                             reading aloud (V3c): the speaker's channel
                             (speech_output.dart), the app's own cutting up
                             (speech_text.dart), one answer read (read_aloud.dart)
  haptics/                   the phone's haptics (H0): the recipes, the level (Full /
                             Subtle / Off) and the lab's tuning, kept in the device's
                             store, the channel to Haptics.kt (haptics.dart); the lab's
                             measurements – frame meter, keyboard trace (measure.dart);
                             a list's end felt app-wide (list_edge.dart, H1a); an
                             engine's first haptic waits for the stored level (H4b);
                             probe.dart (H5-0): CostProbe times a part's build,
                             layout and paint while the frame meter records, and
                             the report takes the slowest frames apart by them;
                             ProbeBinding (H5a-1, main) times each frame's phases
                             (anim, micro, build, layout, paint, post) beside them
  mirror/                    notification mirroring seen from Dart: the method channel to
                             the Android side (mirror_platform.dart), the controller that
                             hands the token over and wipes on unpair
  persona/                   the personal profile as the app sees it: load, edit, the copy
                             of the part for the General chats (persona_controller.dart)
  notes/                     the notes (J3): their own database (`delve_notes`), the
                             phone's writes (notes_repository.dart), one sync with the
                             server (notes_sync.dart), the assistant's mailbox
                             (notes_mailbox.dart), the controller and NotesHost; what
                             the list reads out of a note, the search and the task
                             sections (J4a, J4b: note_text.dart), the list's
                             providers (notes_list.dart)
  attachments/               pickers, photo resizing, uploads (ComposerAttachments),
                             the image cache
  share/                     Share to Delve: the method channel (share_channel.dart), the
                             waiting share, ShareHost (opens the screen)
  sync/                      WebSocket client: engine (connection, outbox, requests),
                             reducer (events → database), resync, live runs, transport
  push/                      notifications: FCM transport, controller (token, taps),
                             background handlers, notification texts (design 18)
  data/credentials.dart      token and server URL in Android secure storage
  data/wake_store.dart       the waking device (W1) in Android secure storage
  data/db/                   drift tables and queries; store.dart: server objects → rows
  ui/chat/                   chat pieces: run rail, tool step card, composer, Markdown,
                             attachments (chips, tiles, viewer); the chat's motion
                             (H2b): send_flight.dart (what is sent rises into its
                             bubble and follows it), streaming_text.dart (the even
                             reveal, the caret), new_below.dart ("↓ N new",
                             "↓ Approval needed"), arrival.dart (what comes below
                             opens its room), approval_motion.dart (an approval
                             comes and goes in its step's place), message_press.dart
                             (a long press lifts a message, its menu docks: Copy,
                             Copy as Markdown, Select text – an answer's text in a
                             sheet –, Quote; the user's own: Copy, Quote; H4b: the
                             assistant's too, its menu over the dim)
  ui/                        shell (bottom navigation), screens, shared widgets;
                             format.dart: list times, previews, error texts; the
                             motion pieces (H1b): delve_sheet.dart (every sheet one
                             does not type in), pressable.dart (cards and tiles give),
                             rolling_text.dart (a number that rolls; H4: a name that
                             rolls as a line); delve_refresh.dart (H2a: every list's
                             pull to refresh, the context level); hold_press.dart (H3:
                             a long press that charges and fires at 450 ms – the Files
                             rows; H4: the News rows, a link's row held copies it);
                             chart_paint.dart (H4: a chart's first draw runs in from
                             the left)
  l10n/app_en.arb            UI strings (English)
test/
  contract_test.dart         models and frames against the backend contract
  theme_test.dart            theme against the design tokens
  database_test.dart, app_test.dart, session_test.dart, rest_client_test.dart, …
  chat_list_test.dart        list query, paging, archive, the Chats screen states
  chat_screen_test.dart      the chat with a fake ChatActions: runs, steps, composer
  reducer_test.dart          recorded WebSocket conversations replayed into the database
  sync_engine_test.dart      the connection against a local fake WebSocket server
  dashboard_test.dart        water readings, the week, the brief, the Dashboard screen
  schedules_test.dart        cron presets and texts, the Schedules list and editor
  watches_test.dart          watch texts, the watch push, the Watches list and detail, the
                             Dashboard card, Settings → Watch hits
  attachments_test.dart      resizing bounds, uploads and retries, REST, the chat's "+",
                             tiles and "Send again"
  share_test.dart            shared payloads, the method channel, the Share to Delve screen
  terminal_test.dart         key line, secrets, sticky keys, the connection with a fake
                             SSH dialer (pins, refusals, reconnects, background, resize),
                             the lock and the service
  terminal_screen_test.dart  the tab: setup, trust, denied, lock, host key changed,
                             reconnecting, the extra keys, selection, Terminal settings
  terminal_tabs_test.dart    session lists, names and tmux commands, saved tabs,
                             the service's tabs: saved, new, kept / parked, closed,
                             moved, renamed, killed
  terminal_tabs_screen_test.dart  the tab bar, +, the sessions sheet, the tab menu,
                             rename, kill, the empty state, dragging a tab
  mirror_test.dart           the Android side's report, the method channel, the token's
                             hand-over and the wipe, More → Mirroring
  persona_test.dart          the profile's REST calls, the controller and the phone's copy
                             for General, More → About me and its editors
  push_test.dart             pushes → notifications, Deny in the background, the
                             controller with fakes, Settings → Notifications
  support/                   fake REST server (a dio adapter), fake WebSocket server,
                             recordings, the app harness
  fixtures/contract/         contract.json (from delve-backend), samples.json (generated)
  fixtures/design/           delve_tokens.json (from the design system)
  fixtures/ws/               WebSocket recordings (tool/ws-record.py)
tool/
  gen_contract_samples.py    regenerates samples.json with the backend serializers
  android-setup.py           one-off Android project settings
  linux-setup.py             one-off Linux runner settings (title, no header bar on Hyprland,
                             one instance)
  linux-install.py           installs the Linux release build for the user: the bundle, a
                             launcher entry and the icon; an update; --uninstall
  ios-install.sh             builds the iOS release, installs it on a connected iPhone /
                             iPad and starts it (devicectl); all; --no-build
  ws-record.py               records WebSocket conversations with a backend
  format.sh                  dart format for hand-written files
```

## Development

First checkout of an empty repository:

```sh
flutter create --org hu.csakos --project-name delve --platforms android .
# then add this repository's files on top, and:
rm -f test/widget_test.dart
python3 tool/android-setup.py      # label, INTERNET, no cleartext, no backup
```

Every change:

```sh
flutter pub get
dart run build_runner build   # freezed, json, drift
flutter gen-l10n              # after a change to lib/l10n/app_en.arb
tool/format.sh
flutter analyze
flutter test
flutter run                                                # device or emulator
```

Generated files (`*.g.dart`, `*.freezed.dart`, `lib/l10n/app_localizations*.dart`) and
`pubspec.lock` are committed; CI regenerates them and fails on any difference.

### Release signing

Release builds use the key named in `android/key.properties` (outside the repository, like
the keystore itself – both are in `.gitignore`):

```properties
storeFile=/home/<user>/keys/delve-release.jks
storePassword=…
keyAlias=delve
keyPassword=…          # the same as storePassword for a PKCS12 keystore
```

Without the file (CI, a fresh clone) the release build is signed with the debug key. Check
the signer with `apksigner verify --print-certs <apk>` (the `keytool -printcert -jarfile`
check sees no v1 signature and prints nothing). An app signed with one key cannot be
updated by an APK signed with another: switching keys means uninstalling (and pairing
again). Keep a backup of the keystore and its password.

### Linux desktop app

The same app runs on the desktop (Hyprland / Wayland, GTK 3). What a platform can do is
`PlatformCaps` (`lib/app/platform.dart`): the Linux app has no FCM – it gets the same pushes
on its WebSocket (`push` frames, backend API 21; `SocketPushTransport`) and shows them as
desktop notifications (swaync: actions, markup escaped) only while its window is not
focused and only while it runs; it has no Android services
(share target, notification mirroring, keep-alive, transfers notification, PDF preview,
camera) and no terminal lock; Terminal, Files and the desktop's clipboard show only after
Settings → Desktop tools (they reach a desktop over SSH – on the desktop itself they are not
needed). Downloads go to the XDG download folder's `Delve` (`~/Downloads/Delve`), images are
resized with the pure Dart `image` package, the token stays in the keyring
(`flutter_secure_storage` → libsecret). Pair it with the same `https://….ts.net` address as
the phone (the backend listens on loopback only).

```sh
sudo pacman -S --needed clang cmake ninja gtk3 pkgconf libsecret   # once
# linux/ was made once with: flutter create --org hu.csakos --project-name delve
#   --platforms linux .  (then rm -f test/widget_test.dart; python3 tool/linux-setup.py)
flutter build linux --release
build/linux/x64/release/bundle/delve          # run it from the build, or
python3 tool/linux-install.py                 # install it for this user; again: an update
python3 tool/linux-install.py --uninstall
```

`tool/linux-install.py` needs no root. It copies the bundle to `~/.local/opt/delve` and writes
a launcher entry (`~/.local/share/applications/hu.csakos.delve.desktop`) and the icon
(`~/.local/share/icons/hicolor/scalable/apps/hu.csakos.delve.svg`, from `linux/packaging/` –
the Android icon's paths on a white plate, centred by their box; in `16x16/` and `22x22/` the
small form without the back plane, from `hu.csakos.delve-small.svg`). The entry is named
after the window's app id (`APPLICATION_ID` in `linux/CMakeLists.txt`): that is how the
compositor, a task bar and the notification daemon find the icon. An update copies the new
bundle next to the old one and swaps them, so a running Delve keeps working and stays the old
version until it is restarted.
**One instance:** starting Delve while it runs opens no second window – the running one comes
to the front (the runner is a unique `GApplication`; a second launch only activates the first
and exits, and under Hyprland also focuses the window by its class, since the compositor may
refuse an activation without a token). Two windows were two sockets of one device and every
desktop notification twice. After an update the launcher therefore still shows the old,
running version: quit it first.
Nothing starts with the session and nothing sits in a tray; there is no `delve` on the `PATH`
either (that name is the backend's CLI) – start it from the launcher, with
`gtk-launch hu.csakos.delve` or as `~/.local/opt/delve/delve`. `--uninstall` removes the three
and leaves what the app wrote (its settings and databases, the token in the keyring);
`--bundle DIR` installs another bundle, for example the CI's `delve-linux-x64` artifact
(`tar xzf delve-linux-x64.tar.gz`, then `--bundle bundle`).

**Quick ask (Ú2):** `~/.local/opt/delve/delve --quick` is a spotlight over the desktop – a
window of its own (a second application id, `hu.csakos.delve.quick`, its window class; one
instance of it beside the app, a second `--quick` brings it to the front). It is only the
command palette's field (660 × 52, the Delve mark) until something is asked, then grows
downwards with the chat: the runner sizes the window to its content over `delve/quick`
(GTK, and under Hyprland `hyprctl` resize + move by the class – centred, its top at 28 % of
the monitor –, at most 16 times a second; `resize`, `maxHeight` – 60 % of the monitor; beyond
that the chat scrolls). It
asks the agent in a new chat with the app's pairing (keyring) and socket but a database of
its own in memory (`lib/quick/`): Enter sends, Shift+Enter is a new line, Esc closes (a run
goes on on the server, the chat stays), Thinking starts off, follow-ups go to the same chat,
an approval is answered there like in the app. **Continue in Delve** (Ctrl+O) starts
`delve --open-chat <id>`: a running app gets the chat over D-Bus (the runner's `open-chat`
action, then the `delve/launch` channel – `lib/app/launch.dart`), a new one opens it once
paired; Quick ask closes. Attachments (Ú2b) as in the desktop composer: Ctrl+V of an image
or of copied files (text pastes), files dropped on the window, and **Region** – the window
hides itself (`delve/quick` `hide` / `show`), `slurp` chooses a region, `grim -g` takes it
(`lib/quick/region.dart`) and the image comes back as a chip under the field; a model that
reads no images leaves them out and says so. `delve --quick --region` starts with a region
(the window stays hidden until then; a cancelled choice closes it), and a running Quick ask
is told over D-Bus (the runner's `region` action). While nothing was asked, typed or
attached, Quick ask closes when it loses the focus (the runner's `focusOut`). The keys and
the floating are the compositor's: a `bind` for `~/.local/opt/delve/delve --quick`, one for
`~/.local/opt/delve/delve --quick --region` (Ctrl+Shift+\\) and a window rule on the class
(float, pin, move to 28 % from the top, no border, no shadow, rounding 16, dim around) in the
Hyprland config.

From a window of 720 dp the desktop app uses the desktop layout (design "27 Desktop –
Workbench"; below 720 the phone layout, unchanged): a rail of areas, the area's panes (list
column · content · inspector, `lib/ui/desktop/panes.dart`) and a status bar. It has a router
of its own (`lib/app/desktop_router.dart`) with the phone's paths (`Routes`); `routerProvider`
is the one in use and a resize across 720 swaps them, keeping the place. Shared screens ask
`DesktopLayout.of(context)`; `context.open(…)` pushes on the phone and goes on the desktop.
Keys: Ctrl+1…0 areas, Ctrl+N / Ctrl+Shift+N new Agent / General chat, Ctrl+, Settings,
Ctrl+B list, Ctrl+I inspector, Ctrl+] its next tab, Ctrl+U a chat's Usage, Ctrl+F the list's
search, Esc an overlay pane. Chats: desktop rows (hover Archive and menu, right-click menu), the
chat in a 720 reading column under a 48 pane header, an agent chat's inspector (Run: steps,
the selected step's output, a waiting approval, context; Usage), Enter sends and Shift+Enter
is a new line. Composer and chat (`lib/ui/desktop/intake.dart`): files dropped on a chat
(`desktop_drop`) and Ctrl+V of an image or of copied files (`wl-paste`; text pastes as before)
are attached like “+”, which opens the file dialog at once, as Ctrl+O does; Ctrl+. stops the
run, Ctrl+T switches Thinking (the open chat registers these keys with the shell); right-click
menus on messages and steps (Copy, Copy command / output, Show in inspector – it pins that run,
“Latest run” lets go); the inspector's Run tab also shows the model and the thinking.
The list column: Archived is a filter of the list (the foot row; Unarchive on hover, and Delete
for General chats with the desktop dialog), 26 px filter chips, a 36 px search, compact empty
states, a draft row for a new chat; J / K / ↓ / ↑ open the next / previous chat, E archives the
open one, Ctrl+Z undoes it (`ListCommands`, outside text fields). Ctrl+F in an open chat searches
it (`lib/ui/desktop/chat_find.dart`); a General chat has a Usage inspector and its model picker
is a popover (`lib/ui/desktop/layers.dart`, with the confirmation dialog). Each area opens again
where it was left (`DesktopPlaces`).
The Dashboard has a 66 px header with the date, the “Needs approval” card above the cards
(`lib/ui/desktop/approvals_card.dart`, desktop only: the answerable approvals, Allow once /
Deny, Ctrl+Enter / Ctrl+Backspace on a focused row, the outcome for 1.5 s) and the cards in
1 – 4 columns (`lib/ui/desktop/desktop_page.dart`); System is one page with its cards side by
side, Observability a grid with the ranges in the header; the local models picker is a popover
there, on the Dashboard and on the status bar's model. Ctrl+R refreshes the open page
(`PageCommands`).
News is a list area (`lib/ui/desktop/list_area.dart`, `news_area.dart`): the list (chips,
sections, the open story selected; J / K step through it) in a 360 list column, the reading
view in the content and the Story inspector (topic with Open topic, sources, Open original,
feedback – back at the end of the column while the inspector is closed); News settings has its
sections in the list column and a topic's description editor in the inspector.
Watches is one too (`watches_area.dart`): the watches as 52 px rows in the list column (New
watch in its header; J / K), the open watch in the content with its listings in tabs – Hits ·
Rejected · Waiting (the listings waiting for the judge load when the tab opens) – and the
selected listing in the Hit inspector (`?hit=`; price, the judge's note, Open link). A double
click on a listing opens its link, right-click has Open link · Copy link; a failing watch
shows the reason with Fix in chat; a green dot marks the watches that run.
Schedules too (`schedules_area.dart`): the schedules with 40 × 24 switches in the list column
(New schedule in its header; J / K), the open schedule's page in the content (timing and its
switch, Run now, Edit, the prompt, where it posts, thinking, the last run; Delete with the
desktop dialog) and its runs in the Runs inspector (`GET /schedules/{id}/runs`, backend API 22;
an older server and the brief show only the last run). The editor replaces the page in the
content: Ctrl+S saves, Esc cancels, both lead back to the page.
Notes is a list area too (J7a, `notes_area.dart`; Components → Notes → “Desktop (Workbench)”,
38-27): a rail item after the Dashboard, in its group, without a digit (in the palette too –
the notes are this device's own, the server or not). The list column: the header “Notes” with
`add` (a new note in the chip's folder; in a Checklist folder the quick-add row) and ⋯
(Folders, Trash), the 36 px search (Ctrl+F; Esc clears it) and the folder chips (28, wrapping)
staying put, then Pinned / Others with the cards in one column, 12 from the sides, at most four
lines of text at 13 / 18 – the open note's card `accent-container`; a Checklist folder's tasks
tick and go to Done as on the phone. J / K step through the notes, Ctrl+R syncs. The content:
the open note's editor in the 720 reading column under a 48 px header – the folder pill at the
left, “Edited 16:48 · synced” (or “not synced yet” while something of it waits for the
upload), pin and ⋯ at the right; no keyboard bar. New note, Folders and Trash open in the
content over the placeholder (their back leads to it); a new note's page stays on
`/more/notes/new` and tells the list which note it made.
J7b: Ctrl+N in Notes is a new note in the chip's folder (in a Checklist folder the quick-add
row; elsewhere still a new Agent chat – `desktopNewProvider`); Ctrl+Shift+C in the editor makes
the caret's line a checklist item, or back. A right click on a card is its menu (Move to… · Pin ·
Duplicate · Select · Delete; on a picked card in Select mode the selection's); Ctrl+click picks a
card, Shift+click the cards from the last one picked – Select mode, its bar in the list header's
place (× · “3 selected” · Pin · Move · Delete · ⋯): Esc ends it, Ctrl+A picks every note shown.
Del sends the picked notes – with none picked the open one – to the Trash, with Undo (a list's
Del: `ListCommands.delete`). Move to and New folder are the desktop's dialog. In the Notes area
the status bar ends with the notes' line (“24 notes · synced 16:48”); a click syncs now, or –
when it cannot – opens the Connection log.
Settings has its sections in the list column and one section in the content
(`settings_area.dart`; the Connection log, Terminal and General chat pages open there too).
Settings → Desktop tools adds, in the desktop layout, Remember pane widths, Open the inspector
by default and the text size (System · 100 · 115 · 130 %, text only); they live in
`desktop.json` in the app's data folder (`path_provider`; `lib/ui/desktop/desktop_prefs.dart`),
with each area's list and inspector widths and whether they are open.
About me (`about_area.dart`): the core's sections and the topic files (marked Cloud where they also
go to the General chats), Add, and what is sent are the list column (`?item=`); a section or a
file opens in its editor in the content (Save: Ctrl+S, Delete with the desktop dialog), what is
sent as a page.
Approvals (`approvals_area.dart`): the whole history – Pending, Expired in agent, Recent – as rows
in the list column (the command in full, the countdown or the outcome and who; J / K), the open
approval in the content (its class, the chat it came from, the command with Copy, the state,
Allow once · Deny · Allow for session; Ctrl+Enter / Ctrl+Backspace, why the agent asks) and its
chat's run in the inspector. The status bar's approvals segment opens the newest one that can
still be answered.
Terminal (with Settings → Desktop tools on; `terminal_area.dart`): the machine's tmux sessions are
the list column (New session first; a click opens or brings forward its tab, right-click has
Rename and Kill), the tabs and the terminal the content – no extra keys row; the wheel scrolls
(tmux's wheel steps, or the scrollback), a mouse drag selects cells, Ctrl+Shift+C copies and
Ctrl+V pastes (xterm's own keys).
The dock (`lib/ui/desktop/dock.dart`, with Terminal on): the same tabs under the content of any
area – the list column and the inspector keep their height (pages without them, such as the
Dashboard, are `DesktopPanes` with the content alone). Ctrl+` (the key under Esc, whatever the
layout makes of it) opens it with the focus in it, takes the focus into it, and from inside
closes it; Shift+Esc gives the focus back without closing (Esc stays the terminal's). A 34 px
tab row (right-click: the tab's menu; `+`; “ssh host · tmux · cols × rows”; `open_in_full` to
the Terminal area; close), the terminal at 12.5; the edge drags the height (160 – 60 % of the
content, double-click 262), kept with the panes in `desktop.json`. The Terminal area's
`dock_to_bottom` (and Ctrl+` there) sends the tab to the dock under the area left last. The
connection, the scrollback and a selection are the `TerminalService`'s, so the dock under
another area shows the tab as it was. While the focus is in the dock its keys are the
terminal's: the chat's and the list's keys stand back; an editor in the content (a schedule,
About me) keeps the list's J / K / E / Ctrl+Z out too (`EditorScope`).
The layers (`palette.dart`, `shortcut_sheet.dart`): Ctrl+K (or the rail's Search) opens the
command palette – 660 wide, 84 from the top, on the scrim. Empty it lists Now (the approvals
that can be answered and the live runs – an approval is opened from here, never answered),
Go to (every area, as it was left), Recent chats and Actions; typing (accents ignored, the
words marked) gives Now · Chats (archived too) · News (the stories the app holds) · Pages
(the areas, the Settings sections, News settings, Archived, the connection log) · Actions.
↑ / ↓ move, Enter runs, Esc or Ctrl+K closes. ? (outside text fields, editors and terminals)
opens the shortcut sheet: three columns of the keys that work now (`shortcutColumns`;
Terminal and Files only with the tools on). The rail's tooltips open 8 px to its right after
500 ms, with the key in a key cap (`RailTooltip`).
Popovers and dialogs (`layers.dart`, L2d3): Ctrl+M (and the palette's “Switch the local
model”) opens the local model picker over the status bar's model – ↓ / ↑ go round the presets
that can be loaded, starting from the loaded one, Enter picks, Esc closes. What is a bottom
sheet on the phone hangs under its control here (`showDesktopPopover`: the General effort list
on a right click of the Thinking pill, the schedule editor's chat picker) or is a dialog
(`showDesktopDialog`: a file's details, the About me previews; a General model that reads no
images offers another model in the confirmation dialog); a terminal tab's right-click menu is
the desktop's context menu, and the Terminal menu has no “Sessions” (they are the list column).
The in-app approval notice (`approval_notice.dart`, L2d4): an approval that arrives while the
window is in front and its chat, Approvals or the Dashboard is not the open page shows at the
bottom right of the area (380 wide, 16 from the edge and the status bar): the chat as a link,
the command in full, the countdown, Allow once / Deny. It stays until answered (the outcome
for 1.5 s), closed or opened; one at a time – a second one only counts in the status bar.
Sub-pages (`DesktopSubPage`, L2d3b): what the phone pushes over Settings – the connection log,
Terminal settings, General chat settings – and a News feed's page are pages of the content
here: the 48 px header (a back arrow while the area has a page under it), the phone's body in
the 680 px column, no app bar; the phone key's lines and the settings' model pickers are
dialogs.
The Inbox (`inbox_area.dart`, `inbox_detail.dart`, `inbox_block.dart`, `lib/app/inbox.dart`;
L2e, backend API 23 – `kInboxRevision`; with an older server the rail, the palette, the
shortcut sheet and Ctrl+1 leave it out): the first rail item, with a badge of its open items (warn while one of them is
an approval that can be answered). One list of what needs the reader, read from
`GET /api/v1/inbox` and kept in memory (`inboxProvider`: read again on `inbox.updated`, on an
approval, a watcher's listing, a News round, a failed model switch, a schedule's change, and
once a minute): approvals, late approvals, watcher hits, must-reads, a feed failing three
rounds, a failed model switch, a failed or missed schedule – three-line rows, newest first,
then “Done today” (collapsed) and the keys at the foot. The content shows the open item under
“Inbox · i of N” with previous / next and Done: an approval is the approval page (answered
here, never cleared), a hit its listing (Open link clears it), a must-read the reading view
(cleared, then marked read, once it was on screen for 2 s), a notice what failed with a link
into its area; the inspector shows the approval's run, the hit's watch or the Story. J / K
step, Enter goes into the content, E clears the open item and moves on, Ctrl+Z (or Undo on a
row, in the content, in the list's snackbar) brings the last cleared one back – a story that
was read comes back unread. An item that leaves while it is open stays on screen; an approval
that was answered (here or anywhere) says how it ended in its row for 1.5 s before the row
goes. The count shows in three more places, always the same number: the status bar's
“N open” (left group, after the connection; a click opens the Inbox; absent at zero, and in a
window under 900 px while the approvals segment is there), and the Dashboard's Inbox block
(`inbox_block.dart`) under News – the three newest items the “Needs approval”
card does not show as 32 px rows (icon, the kind's word in an 86 px column, the gist in one
line, the time; a row opens its item, the header the Inbox), then “+ N more · the N approvals
are in the card above”; with nothing open one line, “Nothing needs you · last cleared HH:mm”.
A hit whose link is opened from its watch – the Watches area, the Hit inspector, the
Dashboard's Watches card – leaves the Inbox too (`openHit`). A schedule whose time passed
without a run (`last_error: missed`) reads “Missed its last time” on the Schedules pages
instead of “Last run … · Failed” (`scheduleMissed`). The phone has no Inbox.
Focus and keys (`pane_focus.dart`): every pane has its own focus point (`PaneFocus`). F6 /
Shift+F6 go round the list, the content, the dock (when open) and the inspector, the pane
drawing the 2 px accent ring after a key; a click on a row gives its pane the focus without
it. Enter on a pane runs the selected row's own Enter (a watch's hit: its link), else from the
list goes into the content – at the composer when it has one (`PaneEntry`); Esc from the
content goes back to the list. Shift+F10 (or the menu key) opens the selected row's menu
(`SelectedRows`; the Files table its cursor row's). The chat is one `SelectionArea` on the
desktop (`DesktopSelectable`): text is selected across messages and Ctrl+C copies it.
Files (`lib/ui/desktop/files_area.dart`, with Files on): Home, Downloads, Documents, the file
system and the trash in the list column, the transfers at its foot; the folder as a table in the
content (breadcrumb header with Upload, New folder, refresh and the menu; Name · Size · Modified,
a header click sorts; rows 32) and a foot line with the count. A click selects (Ctrl: in or out,
Shift: a range – `filesPickProvider`, one folder's pick), a second click on the same row opens it
(a folder in the table, a file in the preview page pushed over the folder, so its back and an
editor's unsaved changes work as on the phone); right-click is the phone's actions sheet as a
menu (on a selection: Download, Copy, Move, Copy paths, Trash). With the focus in the table:
J / K and ↓ / ↑ step, Shift+↓ / ↑ widen, Enter opens, Backspace goes up, Ctrl+A selects all,
Esc clears. The inspector: Preview (an image, the start of a text file, or Open) · Info (Ctrl+]),
for several items or none their count / the folder's file system. In the preview page Esc goes
back and ← / → page through a folder's images.
The operations (L2c4c2), with the focus in the table: Ctrl+C / Ctrl+X put the selection on the
clip (it stays selected), Ctrl+V pastes the clip here – or, without one, uploads what the
desktop's clipboard holds (files copied in a file manager, an image); F2 renames, Del moves to the
trash (Undo), Shift+Del deletes for good after asking, Ctrl+O uploads. Files dropped on the folder
are uploaded into it (folders are left out). Upload goes straight to the file dialog; the paste
bar keeps to 560 px. The trash opens over the folder as 32 px rows (where it was, deleted, size,
Restore; right-click: Restore to … · Delete permanently) with Empty trash in the header; Esc goes
back. The inspector's image previews are cleared when the area is left.

Widget tests run as the phone; a test passes `caps: PlatformCaps.linux(host: …)` to
`pumpDelve` for the desktop, and `window: Size(1440, 900)` for its desktop layout.

### iPhone and iPad (I0)

The same app runs on the iPhone and the iPad, built on a Mac. `PlatformCaps.ios(tablet:)`:
the iPhone is a phone (the phone layout), the iPad a tablet (`DeviceKind.tablet`) – the
desktop layout from 720 dp, as the computer, the phone layout in a narrow Split View;
the tablet is a screen whose shorter side is 600 dp or more. Both have Terminal, Files and
the clipboard without a switch, Face ID as the terminal's lock, the camera and Wake the
computer; they have no Android services (assistant, mirroring, share target, keep-alive,
transfers notification) and, for now, no push (I3: APNs needs the paid Apple Developer
Program). Haptics, the PDF pages, the Files app and Open / Share came with I2 (below).

The Mac: macOS 15 (Sequoia), **Xcode 26.2** with the iOS platform
(`xcodebuild -downloadPlatform iOS -architectureVariant arm64` – without it Xcode says
"iOS 26.2 is not installed" even for a device build), CocoaPods, Flutter 3.41.9. An app
built with the iOS 26 SDK runs on iOS 27; Xcode 26.2 installs and starts it there with
`devicectl`, but `flutter run` does not list an iOS 27 device – so there is no hot
reload, the release build is installed:

```sh
# ios/ was made once with: flutter create --org hu.csakos --platforms ios .
#   (then rm -f test/widget_test.dart; Podfile and IPHONEOS_DEPLOYMENT_TARGET 15.0 –
#   firebase_messaging needs 15)
tool/ios-install.sh                  # build, install on the one available device, start
tool/ios-install.sh all              # every available device (the iPhone and the iPad)
tool/ios-install.sh --no-build all   # the last build again
```

Signing is automatic with the team in `ios/Runner.xcodeproj` (`DEVELOPMENT_TEAM`): a free
Apple ID (a Personal Team) – an install runs for 7 days, then install again (the app's data
stays), at most 3 such apps on a device. The first build of a new bundle ID or on a new
device goes through Xcode once (Runner → Signing & Capabilities → the team, the device as
the destination, ⌘B), which registers the device and makes the profile. If `codesign` asks
for the keychain at every file, allow it once for good:
`security set-key-partition-list -S apple-tool:,apple:,codesign: -s ~/Library/Keychains/login.keychain-db`.
A device needs Developer Mode (Settings → Privacy & Security; it shows after the device was
connected to Xcode once) and, after the first install, the developer trusted (Settings →
General → VPN & Device Management). A device that is locked (or not trusting yet) gets the
install but not the start; the script goes on to the next one.

I1: the icon is the F1a of `linux/packaging` rendered full-bleed (iOS rounds the corners),
the glyph 1.5 of 72 right of the box centre (iOS only – Android and Linux keep theirs),
into `ios/Runner/Assets.xcassets/AppIcon.appiconset`; the launch screen is the app's dark
background. On the iPad the desktop shell keeps clear of the status bar (the rail's colour
under it; the status bar row stays at the bottom edge) and the pairing page has the
phone's touch sizes;
on iOS the terminal's extra keys end with a keyboard-down key (`PlatformCaps.hideKeyboardKey`
– iOS has no back gesture to put the keyboard away).

I1c: on iOS a touch outside a text field puts the keyboard away (`keyboardTapAway`: an
`EditableTextTapOutsideIntent` action over the app; the composer and the Chats search keep
their own controls inside the field's `TextFieldTapRegion`), and so does a drag on the chat;
the nav bar floats 7 above the iPhone's home indicator (`homeIndicator`), not 8 above its
whole 34-dp area. The iPad (touch only): the shell gives its pages the on-screen keyboard
less the status bar row it covers first; the Terminal is the phone's there (the extra keys
over the keyboard, a drag scrolls); the Chats search is 40 high. `tool/ios-install.sh` goes
on past a device it cannot reach and lists it at the end (exit 1).

I2: the app's own channels have an iOS side, registered in `AppDelegate`
(`didInitializeImplicitFlutterEngine`):
- `hu.csakos.delve/haptics` (`ios/Runner/DelveHaptics.swift`, the iPhone): the same
  recipes as on Android, each primitive drawn with Core Haptics – a tap (`click`, `tick`,
  `lowTick`) or a short buzz shaped by an intensity curve (`quickRise`, `slowRise`,
  `quickFall`, `spin`; `thud` is a dull tap and its dying rumble) – with the Pixel's
  primitive lengths between the steps, so a recipe keeps its rhythm. A new recipe cuts the
  one playing; the engine is started at launch and on every activation. Settings → Haptics
  and the lab are there as on Android (the iPhone keeps its own tuning). The iPad has no
  Taptic Engine (`PlatformCaps.haptics` false).
- `hu.csakos.delve/files` (`ios/Runner/DelveFiles.swift`): the PDF preview's pages with Core
  Graphics (the answers of `PdfPages.kt`: the page sizes as shown, JPEG pages), a
  download's Open – Quick Look, or the Open in… menu for what it cannot show – and the
  share sheet (General → Export's Share; on the iPad a popover in the middle).

The app's Documents show in the Files app as On My iPhone › Delve (On My iPad › Delve;
`UIFileSharingEnabled`, `LSSupportsOpeningDocumentsInPlace`): the downloads go straight
there (`IosDeviceFiles`), and the texts name that folder (`downloadFolderProvider`). The
databases live in Application Support on iOS (`lib/data/db/db_location.dart`); one that an
older build left in Documents moves there, with its journals, when it first opens.

### Push (Firebase)

`android/app/google-services.json` (Firebase console → the project's Android app,
`hu.csakos.delve`) is not in the repository: keep a local copy there; CI writes it from
the `GOOGLE_SERVICES_JSON` secret. Without the file the Google Services Gradle plugin is
not applied, the app builds and runs, and Settings says it cannot receive notifications.
The server needs its own service account key (delve-backend README, "Push
notifications").

### Backend contract

`test/fixtures/contract/contract.json` is a copy of `delve-backend/docs/contract.json`.
When the backend changes it:

1. copy the new file here;
2. regenerate the samples from a `delve-backend` checkout with its venv active:
   `python ../delve-app/tool/gen_contract_samples.py > ../delve-app/test/fixtures/contract/samples.json`
   (add sample values for new keys to the script);
3. `flutter test test/contract_test.dart` names every model, event or frame to update;
4. raise `kMinApiRevision` (`lib/api/protocol.dart`) when the app starts to rely on the
   new revision.

Unknown event types are kept as `UnknownEvent`, so an additive backend change does not
break an older app.

### WebSocket client

`lib/sync/sync_engine.dart` keeps one socket to `wss://<server>/api/v1/ws` while the app is
in the foreground (it closes 60 s after the app goes to the background; there is no
background service). States: `offline → connecting → awaitingHello → live ⇄ backoff`, plus
`authFailed` (close 4401: the token is forgotten and the app goes back to pairing).

- **Resume:** `hello {last_seq, epoch}` from `sync_state`. A new epoch (server restart),
  `resync_required` or a first connection reloads over REST instead (`sync/resync.dart`:
  conversations, run queue, approvals, and every conversation that looks unfinished),
  written in one transaction with the new position.
- **Events** are written in batches (80 ms) in one transaction together with `last_seq`,
  so after a crash nothing is lost or applied twice; the reducer (`sync/reducer.dart`)
  only upserts. Text deltas, interim remarks and context samples of a running run stay in
  memory (`liveRunsProvider`) until the final message arrives.
- **Reconnects:** backoff 1 → 30 s with jitter, at once after a network change; 45 s
  without a frame (the server sends a keepalive every 20 s) counts as a dead socket.
- **Outbox:** `sendMessage` stores the message first and sends it with its `client_msg_id`
  once live; unanswered sends are repeated with the same id (the backend is idempotent).
  Approval answers are never queued: without a live socket they fail with `NotConnected`.
- **Connection log:** the last 500 entries in the database (Settings → Connection), kept
  across unpairing.

#### Recordings

`test/fixtures/ws/*.jsonl` are conversations recorded with `tool/ws-record.py`; the
reducer tests replay them and compare the database with what the server said last. The
committed ones come from `delve-backend` with its fixture-replaying fake Hermes. To record
against the development backend (never production):

```sh
cd ~/delve-backend && . .venv/bin/activate && set -a && . ~/.config/delve/dev.env && set +a
DELVE_TOKEN=$(cat ~/.config/delve/dev.token) python ../delve-app/tool/ws-record.py \
  --url http://127.0.0.1:8700 --note "dev backend, Qwen3.8-27B"
```

The script redacts the token, the home directory, the user name and tailnet names; any
approval a scenario does not expect is denied. `late` (about six minutes) is only recorded
when named.

### Design tokens

The theme follows the Delve design system (Direction C, "Depth", no glow).
`test/fixtures/design/delve_tokens.json` is the design's Flutter token export; when the
design changes, replace it and `flutter test test/theme_test.dart` lists what differs.
Widgets use `Theme.of(context)`, `context.delve` (`DelveColors`), `DelveText` and
`DelveTokens` — never raw colours or sizes.

## CI

`.github/workflows/ci.yml`: gitleaks; `pub get`, generated code current, format,
`flutter analyze`, `flutter test`; a debug APK as a build artifact (with push when the
`GOOGLE_SERVICES_JSON` secret is set); the Linux release bundle (Ubuntu 24.04), which
`tool/linux-install.py` installs into an empty home, updates and removes again (the launcher
entry goes through `desktop-file-validate`), kept as the `delve-linux-x64` artifact.

## Pre-commit hook

`.githooks/pre-commit` is the same guard as in `delve-infra` and `delve-backend`
(`git config core.hooksPath .githooks`).
`.gitleaks.toml` (read by the hook and the CI scan) keeps the default rules and exempts
only `ios/Podfile.lock`'s SPEC CHECKSUMS lines – public podspec SHA-1s that look like a
key when a pod's name has "auth" in it.

## License

MIT. The bundled fonts are under the SIL Open Font License 1.1 (`assets/fonts/OFL-*.txt`);
the static instances were cut from the variable fonts in the Google Fonts repository.
