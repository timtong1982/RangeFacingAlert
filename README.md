> **Moved:** This addon now lives in the monorepo
> [SkyesWoWAddons](https://github.com/timtong1982/SkyesWoWAddons)
> ("Skye's WoW Addons"), with English as the base language and Chinese
> support in the `SkyesWoWAddons_zhCN` language-pack addon.
> This repository is kept for history and will not be updated.

# Range & Facing Alert

<img src="icon.svg" width="128" alt="Range & Facing Alert icon">

A World of Warcraft addon that shows a **big, unmissable warning** when an
ability fails because the target is **too far away**, **too close**, or you
are **facing the wrong way** — instead of the game's small red error text
that is easy to miss mid-fight.

Built for **WoW Forever** (Interface `16001`, modern Mainline API family).
Warning text is English or Chinese, following your client language
(`zhCN`/`zhTW` get Chinese; override with `/rfa lang en|zh|auto`).

## Warnings

| Failure | Warning | Colour |
| --- | --- | --- |
| Out of range / too far | `TOO FAR - MOVE CLOSER` / `距离太远 - 靠近目标` | Red |
| Facing the wrong way | `WRONG WAY - FACE THE TARGET` / `方向不对 - 面对目标` | Yellow |
| Target too close | `TOO CLOSE - BACK UP` / `距离太近 - 后退一点` | Blue |
| Must be behind target | `WRONG POSITION - GET BEHIND` / `位置不对 - 绕到背后` | Yellow |

The warning pulses above the centre of the screen, fades after ~1.4s, and
plays a throttled raid-warning sound. It never blocks mouse clicks.

## Install

1. Download the release zip (or copy the `RangeFacingAlert/` folder from
   this repo).
2. Put the `RangeFacingAlert` folder in
   `World of Warcraft\_forever_\Interface\AddOns\`
   so you have `...\_forever_\Interface\AddOns\RangeFacingAlert\RangeFacingAlert.toc`.
3. Restart the client and enable **Range & Facing Alert** on the character
   screen.

> The in-game icon is `RangeFacingAlert/icon.tga`. It is a binary file, so
> it ships in the release zip; from a source checkout, regenerate it (and
> `icon.png`) with `python3 tools/make_icon.py` (needs Pillow). The vector
> source is `icon.svg`.

## Settings

Esc → Options → AddOns → **Range & Facing Alert**, or type `/rfa`, or click
the addon in the minimap addon compartment.

- Enable/disable, **only in combat** (on by default), sound on/off
- Per-warning toggles (too far / wrong facing / too close / wrong position)
- Text size and on-screen duration sliders
- Debug mode (see below)

Position is set by dragging: `/rfa unlock`, drag, `/rfa lock`.

## Commands

```
/rfa                            open settings
/rfa test [range|facing|close]  preview a warning
/rfa unlock | lock              move the warning
/rfa size <24-72>               text size
/rfa lang auto|en|zh            warning language
/rfa combat                     toggle only-in-combat
/rfa sound                      toggle sound
/rfa on | off                   enable/disable
/rfa debug                      print every UI error message to chat
/rfa reset                      back to defaults
/rfa help                       list commands
```

## How it works

When an ability fails, the game fires `UI_ERROR_MESSAGE` with its own
localized error string. The addon matches that string against Blizzard's
global-string constants (`ERR_OUT_OF_RANGE`, `ERR_BADATTACKFACING`,
`SPELL_FAILED_UNIT_NOT_INFRONT`, `SPELL_FAILED_TOO_CLOSE`, …), which are
already localized by the client, plus an English/Chinese substring fallback
in case a client uses different wording. No combat-log parsing, no range
polling, no protected calls — it only displays a warning, it never casts
anything for you.

If a real failure does **not** trigger a warning on your client, run
`/rfa debug`, press the failing ability once, and open an issue with the
chat line it prints — that is the exact error string your client uses.

## Development

- `RangeFacingAlert/RangeFacingAlert.lua` — the whole addon (Lua 5.1).
- `RangeFacingAlert/RangeFacingAlert.toc` — Interface 16001 (WoW Forever).
- `tools/make_icon.py` — renders `icon.png` + `RangeFacingAlert/icon.tga`.
- Editing the `.lua` reloads with `/reload`; TOC or new-file changes need a
  full client restart.

## License

MIT — see [LICENSE](LICENSE).
