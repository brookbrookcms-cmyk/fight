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
drawn from frames, so the plate still looks right.

To use a picture you have uploaded to Roblox instead, set
`CONFIG.heroAssetId = "rbxassetid://123456789"` and it takes priority.

## Layout

**Key gate** — the map at rest behind a dark scrim, with the core burning at
the centre. Beneath it sit a tracked-out wordmark, one key field, and *Get key*
and *Unlock*.

**Universe** — the map itself:

- an accretion disc of lensed photon rings around a black shadow, with the
  edge-on disc crossing in front of it, a hot beaming side, and a long
  anamorphic flare
- six constellation clusters, each star linked to its nearest neighbours,
  labelled with a name and node count
- drifting smoke banks, and long orbits with comets dragging tails
- *Home* and *Pages* pills, a brand seat under the core, and zoom / reset /
  labels tools along the bottom

Pick a cluster and the camera flies to it while the others dim. The game's
still slides up in a bracketed plate, and a panel comes in from the right with
live state, stats, the blurb, an empty Configs slot, *Run* and the loader and
Discord buttons. Run fills a progress strip, then the view falls into the core
and cuts to black.

**Console** — a rail of six sections (Combat, Movement, Parkour, Farming,
Visuals, Settings) beside cards of square switches, dials, choices and fields.
`RightShift` hides and shows it.

All the glow is built from stacks of near-transparent discs, because Roblox
has no radial gradient. That is what keeps the falloff soft instead of
showing hard rings.

## Notes

- *Copy loader* and *Discord* copy `CONFIG.loaderText` and `CONFIG.discordUrl`,
  which are placeholders. Put your own in.
- The five other clusters (Rift Runners and the rest) are set dressing. Their
  panels show *Not installed*. Edit `catalogue` in the portal to change them.
- The control panel is the interface only. The switches do not drive game logic
  yet; wire each callback up to your own code.
