# Hazel

A full-screen star-map portal and control console for Fight in a Town, in
midnight blue. One file: `interface.lua`.

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/brookbrookcms-cmyk/fight/main/interface.lua"))()
```

It opens on deep space with a blue black hole at its centre and asks for a
key. Once the key is accepted the map comes online: every game is a picture
card on one line that runs around the core, and **Run Hazel** drops you
through the core into the console.

## Key system

Keys look like `HAZEL-GMHP-7FNQ` and change every day. Yesterday's key keeps
working, so a key collected late at night is still good in the morning.

Everything lives in the `CONFIG` table at the top of `interface.lua`.

| Setting | What it does |
| --- | --- |
| `keySalt` | Seeds the daily sequence. **Change this and keep it private** — anyone with the salt can generate keys. |
| `masterKeys` | Keys that always work. Yours. |
| `getKeyUrl` | Where players collect a key. The *Get key* button copies it. |
| `keyEndpoint` | Optional. Hazel requests `<endpoint>?key=...` and accepts the key if the reply contains `valid` or `true`. |
| `rememberKey` | Stores a good key in `hazel/key.txt` so Hazel opens straight up next time. |
| `keyFile` | Where that key is stored. |

**Leave `getKeyUrl` blank while you are testing.** *Get key* then fills in
today's key for you, so you can get through the gate without hosting anything.

Set `getKeyUrl` once you have somewhere to send people. If you also host a
checker, point `keyEndpoint` at it and that becomes the authority; the built-in
daily key keeps working alongside it.

### Generating today's key yourself

Your key page needs to produce the same string. The algorithm is a Lehmer
generator (`state = state * 16807 mod 2147483647`) over the alphabet
`ABCDEFGHJKLMNPQRSTUVWXYZ23456789` — no `0`, `O`, `1` or `I`, so nobody
mistypes it:

```
day   = floor(unix_time / 86400)
seed  = (day * 7919 + keySalt * 131) mod 2147483647
key   = "HAZEL-" .. chunk(seed, 4) .. "-" .. chunk(seed * 31 + 7, 4)
```

where `chunk(seed, n)` seeds the generator with `seed`, advances it `n` times,
and takes `alphabet[(state mod 32) + 1]` each step.

## The game picture

The rooftop photograph is embedded in the script as base64 and written to
`hazel/hero.jpg` on first run, then loaded through `getcustomasset`. No upload
and no asset id needed.

Executors without `writefile`/`getcustomasset` fall back to a painted skyline
drawn from frames, so the cards and the picture frame still look right.

To use a picture you have uploaded to Roblox instead, set
`CONFIG.heroAssetId = "rbxassetid://123456789"` and it takes priority.

## Layout

The portal covers the whole screen on a phone, a tablet or a PC. The map is
scaled to fit the screen, sits below Roblox's top bar, and the space around it
is filled with stars. It refits when the window changes.

**Key gate**: the map at rest behind a dark scrim, with the core burning at
the centre. Under it are the wordmark, one key field, and *Get key* and
*Unlock*.

**Universe**:

- a rendered black hole in blue and ice white: a photon ring, the far side
  of the disc bent over the top, the near side crossing the shadow, under a
  soft glow and a pulsing flare
- six game cards on **one line** that winds round the core, with light
  running along it. Fight in a Town shows the rooftop still and a LIVE badge;
  the others show a *Not available* picture
- drifting smoke, twinkling stars, long orbits with comets, and parallax that
  leans after your cursor
- *Home* and *Pages*, a brand seat under the core, and zoom / reset / labels
  tools along the bottom

While the portal is open, the game world behind it is blurred with Roblox's
`BlurEffect`.

**Game screen**: pick a card and the camera flies it to the top of the
screen. It opens into a wide picture with a cold glow behind it. Under the
picture, one bar of facts slides up, in three parts:

- the game, its tagline, blurb and Configs
- three readings: online, status and build
- *Run Hazel*, *Loader* and *Discord*

Run fills a progress strip, then the view falls into the core.

**Console**: a dark window in monospace, every corner rounded. The six
sections are tabs on a pill bar, with a lit pill that slides to the chosen
one. The rim is a gradient, the top edge catches a highlight, a sheen crosses
the glass every few seconds, and fireflies drift up through it. `RightShift`
hides it, it can be dragged by its top, and it scales down to fit small
screens.

Hidden, it rests as a **pill button** on the left — the mark, *HAZEL* and a
chevron — floating gently with a glow behind it. Click it to bring the window
back.

**Combat** holds the one feature, **auto dodge**, in a card down the left side
with a pill **ON / OFF** switch. The lit half is the one running, and the
state reads *running* or *paused* beside it. Under the switch, a strip of 26
bars moves while it is working and lies flat when it is paused. Nothing is
drawn over your screen — that switch is the only control.

The other five sections are deliberately empty, waiting on whatever gets
built next.

## Textures

Smooth light can't be built from Roblox frames, so the black hole, flare,
glow, smoke and *Not available* card are pre-rendered pictures embedded in
`HAZEL_ART`. Like the rooftop still, each is written to `hazel/` once and
loaded through `getcustomasset`. If you change one, bump `ART_VERSION` so the
old copy on disk isn't reused.

Executors without `writefile`/`getcustomasset` still work: the core and the
glows are drawn from frames instead.

## Notes

- *Copy loader* copies `CONFIG.loaderText` (the loadstring above) and
  *Join Discord* copies `CONFIG.discordUrl` (`https://discord.gg/9neVAEJkw`).
- Colours are all in the palette table `T` at the top of the file.
- The five other games (Rift Runners and the rest) are placeholders marked
  *Not available*. Edit `catalogue` in the portal to rename, add or remove
  them; the line follows them automatically.
- The console is the interface only. Auto dodge does not drive game logic yet:
  put your code in its `addToggle` callback on the Combat page, where `value`
  is true when it should be running.
- `weave.lua` is a separate script: the working weave and dodge prototype,
  with its own recorder and overlay.
