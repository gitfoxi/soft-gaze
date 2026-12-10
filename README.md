# Soft Gaze

Something to look at while Claude works.

Long Claude Code turns leave you waiting. Soft Gaze fills the screen with a
picture made for a soft, unfocused gaze, and hides everything else. Look at it
the right way and, some of the time, it starts to swim. When Claude needs you,
the picture slowly warms in color and stays warm. Go back when you feel like it.

![Soft Gaze sitting instructions, in six cartoon panels. 1: Sit upright; a bit tired is fine. 2: Set a timer, then forget it, 10 to 20 minutes. 3: Optional: something dull in your ears. 4: Eyes open, rest on one spot, blink normally. 5: Soften, take in the whole view, don't search. 6: If it goes wavy, stay loose, don't grab.](docs/soft-gaze-instructions.png)

The app stands in for the plant and the timer. The same sheet
[to print](Soft%20gaze%20sitting%20instructions.pdf).

## Install

You need macOS 14 or later and Apple's developer tools, with Swift 6
(`xcode-select --install`). It has only been tried on one Apple silicon Mac,
running macOS 27.

```sh
git clone https://github.com/gitfoxi/soft-gaze.git && cd soft-gaze
scripts/install.sh                  # gets the photos, builds, installs in ~/Applications
python3 scripts/hooks.py install    # lets Claude Code nudge it
```

The photos, about 60 MB, come straight from Wikimedia Commons.

The second script adds four hooks to `~/.claude/settings.json`, after a backup.
They run `touch` on one file when Claude finishes, fails, needs permission or
asks a question. `python3 scripts/hooks.py remove` takes them out.

Keep this folder: the app reads its scenes from it. If you move it, run
`scripts/install.sh` again and fix `scenesDir` in `config.json`.

## Use

Open **Soft Gaze**. After that, Control-Option-T or Start, under the eye in the
menu bar, begins another sitting.

| Key | Leaves, and records |
|---|---|
| `k` | keep this scene |
| `x` | drop it; it won't come up again |
| `Esc` or Control-Option-T | no opinion |

The eye menu also has an optional chime.

The nudge works with Claude Code, in a terminal or the desktop app, on this Mac.
Ordinary Claude chats and cloud sessions don't run these hooks.

## Files

In `~/Library/Application Support/SoftGaze/`, all plain text:

- `config.json`: `hotkey`, `chime`, `scenesDir`, and `watch` (below). Read again
  before each sitting. A new hotkey takes effect from the next start.
- `verdicts.tsv`: date, scene, verdict, seconds. To bring a dropped scene back,
  delete its `drop` line.
- `nudge`: anything that runs `touch` on this file nudges the current sitting.

## Adding a picture

Look for an even texture that fills the frame: leaves, water, moss, bark, sand.
Avoid a horizon, sky, faces, text, or one thing that stands out. Landscape shape,
and about 5120 pixels wide or more to look sharp on a 5K display.

Each picture is a scene of its own. Say it's `~/Downloads/photo.heic` and you
want to call it `ferns`. In this folder:

```sh
sips -s format jpeg -Z 5120 ~/Downloads/photo.heic --out scenes/images/ferns.jpg
sed 's/leaves-ivy/ferns/g' scenes/leaves-ivy.html > scenes/ferns.html
```

The first line makes a JPEG 5120 pixels on its long side; leave out `-Z 5120`
if the photo is smaller, or it gets enlarged. The second copies a photo scene
and points it at the new picture.

That's all: no rebuild or restart, and it can come up from the next sitting on.
If it's too bright or too dark, change `brightness(0.82)` in `scenes/ferns.html`;
1 is the photo as it is. To see it without waiting for its turn, run
`scripts/render-scenes.sh` and open `build/renders/ferns.png`.

To remove a picture for good, delete both files. Git ignores `scenes/images/`, so
your pictures stay on your Mac.

## Adding another kind of scene

Put an `.html` file in `scenes/`. It should fill any window size and work
offline, because the network is blocked. `window.softGaze.seed` is a number that
changes each sitting and is the same on every display. Nothing should flash or
change brightness quickly, and the middle should be calm, because the app puts a
faint resting spot there.

`scripts/render-scenes.sh` draws every scene into `build/renders/` to look at.

## Claude on other machines, over SSH

1. Copy `scripts/hooks.py` there and run `python3 hooks.py install --remote`.
2. Add the machine's SSH name to `watch`, like `"watch": ["pad"]`.

`ssh` has to work without asking for a password. During a sitting the app keeps
one connection open to each machine. Nothing on the Mac is opened to the network.

## Photo sources

All CC0, downloaded from Wikimedia Commons by `scripts/get-photos.sh`.

| Scene | Photo | By |
|---|---|---|
| leaves-ivy | [Searching for leaves](https://commons.wikimedia.org/wiki/File:Searching_for_leaves_(Unsplash).jpg) | Yousef Espanioly |
| leaves-green | [Deep Wild Green](https://commons.wikimedia.org/wiki/File:Deep_Wild_Green_(Unsplash).jpg) | Amith Nair |
| leaves-veined | [Green and white leaf pattern](https://commons.wikimedia.org/wiki/File:Green_and_white_leaf_pattern_(Unsplash).jpg) | Paweł Wiśniewski |
| water-silver | [Ripples on the surface of the Jacques-Cartier River](https://commons.wikimedia.org/wiki/File:Ripples_on_the_surface_of_the_Jacques-Cartier_River.jpg) | Wilfredo Rodríguez |
| water-sunset | [Rippled Water Lake](https://commons.wikimedia.org/wiki/File:Rippled_Water_Lake.jpg) | Free Nature Stock |

## Decisions

- **2026-12-10: photos are downloaded at install, not kept here.** It keeps the
  repository small and the photos tied to their sources. Each is checked
  against a known checksum.
- **2026-12-10: a small Mac app, with each scene its own web file.** A browser
  page wants a click to go full screen, and a real screensaver ends at any mouse
  bump and is hard to nudge.
- **2026-12-10: started by hand, never automatically.** Automatic starts were
  judged too tricky.
- **2026-12-10: a nudge never ends a sitting.** Many turns are shorter than a
  good sitting.
- **2026-12-10: any Claude Code session can nudge.** A hotkey start doesn't say
  which one is being waited on.
- **2026-12-10: each photo is its own scene,** so dropping one doesn't drop the
  others.
- **2026-12-10: the windows are non-activating panels.** Ordinary windows lost
  the keyboard, because macOS does not always let a background app come forward.
- **2026-12-10: the app closes itself in two cases only:** it can't hold the
  keyboard, or it has frozen. Otherwise keys could reach a hidden window (Esc
  would interrupt Claude), or a frozen app could trap you.

## License

MIT; see `LICENSE`. The photos are CC0 and not part of this repository.
