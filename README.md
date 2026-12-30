# Hazel

A full-screen star-map portal and control console for Fight in a Town, in
midnight blue. One file: `interface.lua`.

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/brookbrookcms-cmyk/fight/main/interface.lua"))()
```

It opens on deep space with a blue black hole at its centre: every game is a
picture card on one line that runs around the core, and **Run Hazel** drops
you through the core into the console.

## Layout

The portal covers the whole screen on a phone, a tablet or a PC. The map is
scaled to fit the screen, sits below Roblox's top bar, and the space around it
is filled with stars. It refits when the window changes.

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

**Console**: a dark window in monospace. The six sections are tabs across the
top, with a lit underline that slides to the chosen one. `RightShift` hides
it, it can be dragged by its top, and it scales down to fit small screens.

**Auto dodge** sits at the top of Combat's left column, in a card with a plain
**ON / OFF** switch. The lit half is the one running, and the state reads
*running* or *paused* beside it. Nothing is drawn over your screen — that
switch is the only control.

Every other card is an empty shell: the sections and their headings are laid
out, waiting on whatever gets built next.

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
  put your code in `set` inside `dodgeCard`, where `running` is true when it
  should be working.
- `weave.lua` is a separate script: the working weave and dodge prototype,
  with its own recorder and overlay.
