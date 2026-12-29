# Hazel

A soft-glass interface for Fight in a Town. One file: `interface.lua`.

It opens on a key gate. Once a key is accepted it shows the launch screen,
and **Run Hazel** hands over to the control panel.

## Key system

Keys look like `HAZEL-GMHP-7FNQ` and change every day. Yesterday's key keeps
working, so a key collected late at night is still good in the morning.

Everything lives in the `CONFIG` table at the top of `interface.lua`.

| Setting | What it does |
| --- | --- |
| `keySalt` | Seeds the daily sequence. **Change this and keep it private** — anyone with the salt can generate keys. |
| `masterKeys` | Keys that always work. Yours. |
| `getKeyUrl` | Where players collect a key. The "Get a key" button copies it. |
| `keyEndpoint` | Optional. Hazel requests `<endpoint>?key=...` and accepts the key if the reply contains `valid` or `true`. |
| `rememberKey` | Stores a good key in `hazel/key.txt` so Hazel opens straight up next time. |
| `keyFile` | Where that key is stored. |

**Leave `getKeyUrl` blank while you are testing.** "Get a key" then fills in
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
drawn from frames, so the screen still looks right.

To use a picture you have uploaded to Roblox instead, set
`CONFIG.heroAssetId = "rbxassetid://123456789"` and it takes priority.

## Layout

**Key gate** — the photograph behind a glass card: wordmark, key field,
*Get a key* and *Unlock*.

**Launch screen** — the photograph full bleed with a slow push-in, a floating
header, the headline block with live stats, the Run button, a Configs panel
(empty by design) and a shelf of other games.

**Control panel** — a rail of six sections (Combat, Movement, Parkour, Farming,
Visuals, Settings) beside cards of switches, dials, choices and fields.
`RightShift` hides and shows it.

## Notes

- `Copy loader` and the Discord button copy placeholder links — swap them for
  your own in `interface.lua`.
- The control panel is the interface only. The switches do not drive game logic
  yet; wire each callback up to your own code.
