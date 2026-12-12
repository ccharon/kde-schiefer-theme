# Boot screen

Plymouth script theme in the style of a workstation console. A raised banner shows the host name, system,
kernel, machine, CPU and memory. Below it, every unit that systemd starts appears as a log line with the time
since Plymouth started. A sunken bar at the bottom shows the boot progress. Passphrase prompts (for example
for an encrypted ZFS pool) appear as a centered Motif dialog with a padlock over the dimmed screen; Enter shows the OK button
pressed for a moment, a rejected key shows a warning in the next dialog. The screen texts are English. At shutdown the lines read
"stopping" and the bar is hidden.

## Files

| File | Purpose |
|---|---|
| `make_plymouth.py` | renders the glyph atlases (Noto Sans Mono, Noto Sans Bold; UI scale 1, 1.5, 2, 2.5 and 3), the emblem, the lock and warning pictograms and the 1 px colors for every palette in `colors/` into `palettes/<palette>/`, and fills the glyph tables into `schiefer/schiefer.script.in` |
| `schiefer.script.tmpl` | the Plymouth script; source of `schiefer.script.in` |
| `render_icon.qml` | renders the emblem (`greeter/kit/Emblem.qml`) and the dialog pictograms lock and warning (`greeter/kit/Pictogram.qml`) |
| `schiefer-plymouth-info` | writes `/var/lib/schiefer/plymouth/schiefer.script` from the template with the details of this machine, and copies the images of the system palette (`/etc/schiefer/palette`) to `/var/lib/schiefer/plymouth/images` |
| `dracut/90schiefer-plymouth/` | runs `schiefer-plymouth-info` for the kernel being built and copies the script into the initramfs; active only while `schiefer` is the default Plymouth theme |
| `build-test-plymouth.sh`, `test-plymouth.sh` | test tools, see below |

Run `make_plymouth.py` after changing the template, a palette, `Emblem.qml` or `Pictogram.qml`. Its output in `schiefer/` and `palettes/` is committed.

## How it works

- Plymouth 22 copies neither its label plugin nor fonts into the initramfs, so `Image.Text` is not available
  during early boot. The script crops glyphs from the atlases instead. The UI scale follows the pixel height
  (below 1550 px: 1, up to 4K: 2). With exactly one connected screen `schiefer-plymouth-info` reads its height
  in mm from the EDID and writes it into the script; a dense panel (laptop) then goes up until a log line gets
  about 6 mm. The EDID never lowers the scale, because large monitors are viewed from further away. At least 30 lines of the small font stay on the screen.
- Plymouth's progress is an estimate from the unit times of the last boot (`/var/lib/plymouth/boot-duration`).
  The dracut module copies that file into the initramfs, otherwise Plymouth has no estimate there.
  Plymouth writes the file with the locale's decimal separator (`0,159` in German),
  but reads it in the initramfs in the C locale and ignores it there, so the copy gets decimal points. The bar
  holds while a prompt waits and shows 100 % when Plymouth quits.
- Plymouth cannot read machine details at boot. `schiefer.plymouth` points `ScriptFile` to
  `/var/lib/schiefer/plymouth/schiefer.script`, which `schiefer-plymouth-info` writes at every dracut run
  (and once at installation). The shutdown screen reads the same file from the root file system.
- The images are colored per palette. `ImageDir` points to `/var/lib/schiefer/plymouth/images`, which holds
  only the set of the system palette, so the initramfs carries one set. Plymouth's own dracut module copies
  that directory before `90schiefer-plymouth` runs, so the Schiefer module replaces the copy with the fresh set.
- systemd sends Plymouth the name of every unit it starts or stops. It does not send the result, so the
  screen shows no OK or FAILED column. Escapes of printable ASCII such as `\x2d` in unit names are shown as
  plain characters.

## Known limitations

- Plymouth 22 adds a display that appears after start (simpledrm replaced by the DRM driver) to the script
  plugin, but the script never draws on it: the screen stays blank, prompt included. The theme needs a
  Plymouth with the script display hotplug fix (newer upstream, or a user patch for 22).
- Characters missing from the glyph atlases show as one `?` per byte.
- A prompt asked again after it was answered or cancelled (Ctrl+C), even by another tool, reports a rejected
  passphrase.
- The layout is fixed at start; a screen that changes size later keeps it.
- Plymouth's automatic device scale 2 (HiDPI laptops) makes the script lay out in halved pixels and enlarges
  the scale 1 glyphs, so the text is soft. `DeviceScale=1` in the `[Daemon]` section of
  `/etc/plymouth/plymouthd.conf` keeps the text sharp; the script then picks the scale itself. Rebuild the
  initramfs afterwards.

## Testing without rebooting

`test-plymouth.sh` runs Plymouth with its x11 renderer in an isolated KWin session. Plymouth runs as
namespace root (bwrap) with a private `/dev`, `/run` and network, so it touches neither the real Plymouth,
the graphics card nor the consoles. The status feed is the list of units active on this machine.

```bash
plymouth/build-test-plymouth.sh ~/plytest          # once: Plymouth 22 with tracing and a fixed x11 renderer
PLY_PREFIX=~/plytest plymouth/test-plymouth.sh out.png            # boot
PLY_PREFIX=~/plytest plymouth/test-plymouth.sh out.png password   # passphrase prompt
PLY_PREFIX=~/plytest plymouth/test-plymouth.sh out.png password-retry   # prompt after a rejected key
PLY_PREFIX=~/plytest plymouth/test-plymouth.sh out.png password-enter   # OK button pressed
PLY_PREFIX=~/plytest plymouth/test-plymouth.sh out.png shutdown
BR_WIDTH=3840 BR_HEIGHT=2160 BR_MM=336 PLY_PREFIX=~/plytest plymouth/test-plymouth.sh out.png
PLYMOUTH_FORCE_SCALE=2 BR_WIDTH=2560 BR_HEIGHT=1600 PLY_PREFIX=~/plytest plymouth/test-plymouth.sh out.png
```

| Variable | Type | Default | Effect |
|---|---|---|---|
| `PLY_PREFIX` | path | none, required | Plymouth 22 installation prefix (`/usr` for the distribution build, which logs nothing) |
| `BR_WIDTH`, `BR_HEIGHT` | pixels | 1600, 1000 | size of the virtual screen |
| `BR_MM` | mm | 0 | screen height for the UI scale; 0 scales by pixel height |
| `PALETTE` | name | `schiefer` | image set from `palettes/` |
| `PROMPT` | text | a ZFS passphrase prompt | prompt of the password scenes; must not contain `\|`, `&`, `"`, `$`, a backquote or a backslash |
| `KEEP` | any | unset | keeps the work directory with the Plymouth trace and prints it on stderr |

The distribution build of the x11 renderer keeps showing the first frame under Xwayland, and Gentoo builds
Plymouth without tracing. `build-test-plymouth.sh` fixes both in its own copy.
