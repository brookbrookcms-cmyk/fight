# Hazel

A star-map portal and control console for Fight in a Town. One file:
`interface.lua`.

It opens on a black void with a collapsing core at its centre and asks for a
key. Once a key is accepted the map comes online: each game is a constellation
you can open, and **Run Hazel** drops you through the core into the console.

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
drawn from frames, so the card and plate still look right.

To use a picture you have uploaded to Roblox instead, set
`CONFIG.heroAssetId = "rbxassetid://123456789"` and it takes priority.

## Layout

**Key gate** — the map at rest behind a dark scrim, with the core burning at
the centre. Beneath it sit a tracked-out wordmark, one key field, and *Get key*
and *Unlock*.

**Universe** — the map itself:

- a rendered black hole: a sharp photon ring, the far side of the disc lensed
  over the top, the near side crossing the shadow, and a hot beaming side, all
  under a soft glow and a pulsing anamorphic flare
- six game cards on one smooth line, with light running along it. Fight in a
  Town shows the rooftop still and a LIVE badge; the others show a
  *Not available* picture
- turning smoke, twinkling stars, and long orbits with comets dragging tails
- parallax: the layers lean after your cursor, each by a different amount
- *Home* and *Pages* pills, a brand seat under the core, and zoom / reset /
  labels tools along the bottom

While the portal is open, the game world behind it is blurred with Roblox's
`BlurEffect`.

Pick a card and the camera flies it onto the plate, where it opens up into the
full still while the other cards fade back. A panel slides in from the right
with live state, stats, the blurb, an empty Configs slot, *Run* and the loader
and Discord buttons. Run fills a progress strip, then the view falls into the
core and cuts to black.

**Console** — a rail of six sections (Combat, Movement, Parkour, Farming,
Visuals, Settings) beside cards of square switches, dials, choices and fields.
`RightShift` hides and shows it.

## Textures

Smooth light can't be built from Roblox frames, so the black hole, glow,
flare, smoke and *Not available* card are pre-rendered pictures embedded in
`HAZEL_ART`. Like the rooftop still, each is written to `hazel/` once and
loaded through `getcustomasset`. If you change one, bump `ART_VERSION` so the
old copy on disk isn't reused.

Executors without `writefile`/`getcustomasset` still work: the core and the
glows are drawn from frames instead, as before.

Animation runs every frame (it used to be capped at 30 fps).

## Notes

- *Copy loader* and *Discord* copy `CONFIG.loaderText` and `CONFIG.discordUrl`,
  which are placeholders. Put your own in.
- The five other games (Rift Runners and the rest) are placeholders marked
  *Not available*. Edit `catalogue` in the portal to rename, add or remove
  them; the line follows them automatically.
- The control panel is the interface only. The switches do not drive game logic
  yet; wire each callback up to your own code.
