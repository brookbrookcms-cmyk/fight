# Hazel

A full-screen launcher and control console for Fight in a Town, in midnight
blue. One file: `interface.lua`.

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/brookbrookcms-cmyk/fight/main/interface.lua"))()
```

It opens on a night sky (aurora, stars, mist and fireflies) and asks for a
key. Once the key is accepted the launcher comes up. **Play with Hazel** loads
the console.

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

The launcher covers the whole screen on a phone, a tablet or a PC. It is laid
out on a 1280 × 720 canvas that is scaled to fit whatever screen it is on,
keeps clear of Roblox's top bar, and resizes when the window does.

**Key gate**: a rounded glass card in the middle of the sky. It has a key
field, *Get key* and *Unlock*, and a footer line that copies the Discord
invite.

**Launcher**:

- a top bar with the Hazel mark, a *Key active* chip and a close button
- the chosen game on the left, large: status, name, tagline, blurb, then
  *Play with Hazel*, *Join Discord* and *Copy loader*
- the game's picture on the right, in a big rounded frame that drifts slowly
  (a *Not available* picture for games that aren't out yet). On screens too
  narrow for it, the picture is hidden
- along the bottom, every game as a card on **one line**, with a spark of
  light running along it. Fight in a Town shows the rooftop still; the others
  show *Not available*. Cards lift on hover; picking one swaps the words and
  the picture with a short slide

The sky has parallax (layers lean after your cursor), and the game world behind
the launcher is blurred with Roblox's `BlurEffect`. *Play* fills the button
with progress, then everything fades out and the console opens.

**Console**: a rounded window with the six sections (Combat, Movement,
Parkour, Farming, Visuals, Settings) as tabs along the top. A lit pill slides
under the chosen tab. Under the tabs are cards of pill switches, sliders,
choices and fields. `RightShift` hides and shows it, it can be dragged by its
top, and it scales down to fit small screens.

## Textures

Smooth light can't be built from Roblox frames, so the aurora, glow, smoke and
*Not available* card are pre-rendered pictures embedded in `HAZEL_ART`. Like
the rooftop still, each is written to `hazel/` once and loaded through
`getcustomasset`. If you change one, bump `ART_VERSION` so the old copy on
disk isn't reused.

Executors without `writefile`/`getcustomasset` still work: the glows are drawn
from frames instead and the aurora becomes soft blobs of colour.

## Notes

- *Copy loader* copies `CONFIG.loaderText` (the loadstring above) and
  *Join Discord* copies `CONFIG.discordUrl` (`https://discord.gg/9neVAEJkw`).
- Colours are all in the palette table `T` at the top of the file.
- The five other games (Rift Runners and the rest) are placeholders marked
  *Not available*. Edit `catalogue` in the portal to rename, add or remove
  them; the line follows them automatically.
- The control panel is the interface only. The switches do not drive game logic
  yet; wire each callback up to your own code.
