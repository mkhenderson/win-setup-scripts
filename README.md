# win-setup-scripts
Note: AI helped me write this script. I directed the project, wrote a good portion of the code myself, did all the testing in Windows 11 VMs, worked through the problems that came up, and wrote the docs. If you spot a bug or issue, let me know!


A couple of PowerShell scripts I use when setting up a fresh Windows install,
mostly so I'm not clicking through the same cleanup by hand every time.

## Debloat.ps1

Gets rid of the preinstalled Windows, OEM, and promo apps nobody asked for
(looking at you, Candy Crush). There's a GUI version, and a console version, and it only
ever removes what you actually choose. I want to make it clear that it's an app remover, not one of those
"optimizer" tools: it doesn't touch Windows Updates, Defender, services, the
registry (other than one restore-point setting it puts back), scheduled tasks,
telemetry, or power settings.

![The Windows Cleanup GUI](screenshots/gui.png)

### What it does

- Shows removable apps that are actually installed on your machine.
- Removes the ones you pick, for every user account, and deprovisions them so new
  accounts don't get them back later.
- Can make a System Restore point first.
- Tells you how many got removed, partially removed (gone for users but still
  provisioned), failed, or weren't there to begin with. In the GUI each app you
  picked also gets marked right in the list after you hit Apply, like this:

  ![Per-app status after Apply](screenshots/gui-status.png)

- If your list looks short, that's just because most of the known apps aren't on
  your PC. Tick "Show known apps that aren't installed" to see the rest greyed out.

### What it doesn't do

- It leaves your files alone: documents, pictures, downloads, OneDrive, browser
  data, saved games, none of that gets deleted.
- It should never list the core stuff, so you can't nuke your PC by accident: the MS
  Store, Windows Terminal, Calculator, Photos, Snipping Tool, Windows Security,
  Camera, Notepad, Paint, the Xbox identity/framework bits games need, and the
  .NET / Visual C++ runtimes.
- It doesn't promise to make your PC faster. You get back some disk space and a
  few less startup/background things running. Whether it actually feels snappier
  is between you and your PC (maybe a little placebo but I think it feels a tad snappier without all the windows slop on it...).

### The categories

- **Recommended (ticked by default).** The stuff most people don't want: the Bing
  suite, the Office/Get-Office hub, 3D apps, Solitaire, personal Teams (Chat),
  Skype, Cortana, and preinstalled promo slop (Candy Crush, Spotify, Netflix,
  TikTok, that kind of thing).
- **Optional (unticked by default).** Stuff plenty of people actually use, or that
  could break apps, so you tick them yourself: Xbox apps, Phone Link, Media Player,
  Movies & TV, Copilot, the new unified Teams (might be your work one), Clipchamp,
  Power Automate, Dev Home, the Microsoft 365 companion apps, Windows HDR
  Calibration, Cross Device (Phone Link needs it), and OneDrive (syncing stops,
  your cloud files stay online). All the OEM apps are here too, both the junk and the
  driver/firmware ones (Lenovo Vantage, Dell SupportAssist, HP Support Assistant,
  and the HP/Dell promo apps). Anything that holds your own data is here as well,
  since removing it can lose it: Sticky Notes, OneNote, Journal, and Mail &
  Calendar.
- **Protected (never listed).** The core items above isn't in the tool at all, so
  no mode can pick it.
- **Other installed apps (advanced, GUI only).** Hidden until you tick "Show other
  installed apps". This is everything else installed that isn't on my list, so it's
  stuff I haven't checked. Codecs, runtimes, Store and winget parts, Edge, language
  packs, Office's helper bits, WSL, Sandbox and the protected apps are filtered out
  of it. If you tick anything from here you get an extra warning before it goes.
  Only tick what you know you don't need.

`-Recommended` mode only touches the Recommended set. Optional, protected and
advanced stuff isn't included. If you want an optional app gone, tick it yourself in the GUI or
pick it in the console menu.

### Running it

**GUI (default).** Right-click `Debloat.ps1` and hit **Run with PowerShell**, or
from a terminal:

```powershell
powershell -ExecutionPolicy Bypass -File .\Debloat.ps1
```

**Console menu, no GUI.** Numbered list, pick what you want:

```powershell
powershell -ExecutionPolicy Bypass -File .\Debloat.ps1 -NoGui
```

**No prompts.** Removes the recommended set and exits, handy for a fresh setup:

```powershell
powershell -ExecutionPolicy Bypass -File .\Debloat.ps1 -Recommended
```

Add `-SkipRestorePoint` to skip the restore point. It needs admin and will ask
for it. A sign-out or restart helps some of the changes settle.

### PLEASE TAKE A LOOK BEFORE YOU CONFIRM REMOVAL

PLEASE PLEASE PLEASE!!! Read the list of items you checked off before you hit apply. The optional items are unticked for a reason!!
If you're not sure what something is, just leave it. Windows 10 and 11 ship
different apps and Microsoft renames packages between builds, so what you see will
be different machine to machine. The tool only shows what's actually installed and
skips the rest instead of erroring out.

### Testing status

Runtime-tested on Windows 11 Enterprise Evaluation 25H2 (build 26200.6584) in a
Hyper-V VM. What I confirmed there:

- Removing a single optional app and the full `-Recommended` set took out exactly
  what they should; I checked current-user, all-users, and provisioned state after
  each.
- Optional, protected, and everything else installed was left alone, nothing extra
  added or removed.
- The restore-point path worked from a machine with System Protection off: it
  turned protection on, made a point, confirmed it by sequence number, and put its
  temporary setting back after.
- The reported "removed" count matched what I actually saw.
- Both the GUI and the console (`-NoGui`) got run end to end: the GUI opened and
  loaded the list with a working select and Apply/confirm, and `-NoGui` showed the
  menu and took a numbered pick.
- Removals in both were real per-user and all-users uninstalls plus deprovisioning,
  the counts matched independent checks, nothing protected or unrelated got
  removed, and the VM went back to its clean checkpoint after.

The December 2026 GUI update (new layout, the two show toggles, the advanced list,
and per-app status after Apply) was checked on Windows 11 Pro 25H2 by rendering
the real window with real app data and clicking through the toggles and buttons,
without running any removals. The console menu now re-asks on bad input instead
of skipping it, and that was tested by feeding it scripted answers (letters, out
of range numbers, blanks, duplicates, Q/R/A, y/n), not with a real removal run.

Not tested yet (just untested, not known problems):

- The updated GUI doing real removals end to end, including the advanced list.
- The `partial`, `failed`, and `absent` result cases (only clean removals
  happened).
- Removing real OEM and third-party/promo apps (the clean image didn't have any),
  and most of the individual catalog entries.
- The admin self-elevation prompt on its own.
- The restore-point failure/abort path.
- Other Windows editions and builds.

Reversibility during testing came from the Hyper-V checkpoint, not the tool itself.
Removing an Appx package isn't guaranteed to be undoable (see the restore point
note below).

### About the restore point

If you ask for a restore point, the script makes one and checks it actually got
written before removing anything. (Windows normally skips a restore point if it
made one in the last 24 hours, so the script lifts that limit for its own call and
puts the setting back after.) In unattended `-Recommended` mode, if it can't make
the restore point it stops instead of removing stuff with no safety net. In the
GUI and console it will warn you and ask if you want to keep going.

A restore point is a safety net, NOT a guarantee. Removing a Store app isn't always
cleanly undoable. Some apps you can reinstall from the Store after, some stay gone
until the next big Windows update puts them back, and a restore point rolls back
system state but isn't proof every removal can be perfectly undone. If an app
matters to you, don't remove it.
