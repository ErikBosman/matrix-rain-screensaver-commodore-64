# Matrix rain screensaver for the Commodore 64

Matrix rain for the C64, written in 6502 assembly. It has a clock, a Commodore logo, hidden messages in the rain and a low, slowly pulsing hum on one or two SIDs.

![Four screens: white logo, clock in rainbow rain, logo in Commodore colours, rainbow logo](images/screenshots.png)

It runs on a normal C64, PAL or NTSC, with nothing extra needed. An Ultimate 64 can add a second SID and set the clock by itself.

## Getting started

1. Download [`matrix-rain.d64`](matrix-rain.d64).
2. Mount it as drive 8 on your Ultimate, or open it in an emulator such as VICE.
3. Load and run it:

```
LOAD"*",8,1
RUN
```

Press `H` for the list of keys. Any key that is not in the list takes you back to BASIC; type `RUN` to start again.

## Keys

| Key | What it does |
| --- | --- |
| `C` | Next colour: green, blue, yellow, red, purple, grey, moving rainbow |
| `+` `-` | Faster or slower (5 speeds) |
| `D` | Density of the rain (3 settings) |
| `SPACE` | Pause |
| `T` | Enter a hidden text |
| `K` | Clock on or off |
| `U` `M` | Clock one hour or one minute ahead |
| `L` | Commodore logo: white, Commodore colours, rainbow, off |
| `S` | Sound on or off |
| `2` | Second SID on or off |
| `H` | Help |
| Any other key | Quit to BASIC |

The clock and the logo share the same place, so turning one on turns the other off.

## Hidden text

Now and then a message falls down the screen as part of the rain. It starts as "WAKE UP NEO". Press `T` to type your own, up to 16 characters:

- `RETURN` saves the text. An empty text turns the messages off.
- `DEL` erases a character.
- `RUN/STOP` goes back without changing anything.

## Clock

The clock starts at 12:00. Set it with `U` and `M`.

On an Ultimate with the **Command Interface** enabled in the menu, the clock takes the time from the Ultimate and checks it again every 10 minutes.

## Second SID

The program looks for a second SID at `$D420` when it starts. On an Ultimate 64, set the second SID to that address in the menu. For stereo, pan one SID to the left and the other to the right. Without a second SID, only the first one plays and `2` does nothing.

## Keeping your settings

Settings stay in memory when you quit and `RUN` again. To keep them for good, quit and save the program under a new name:

```
SAVE"MY RAIN",8
```

This keeps the colour, speed, density, hidden text, sound, clock and logo settings, but not the time.

## Building from source

You need [64tass](https://tass64.sourceforge.net/), Python 3 and `c1541`, which comes with [VICE](https://vice-emu.sourceforge.io/).

```bash
./build.sh
```

This makes `matrix.prg` and `matrix-rain.d64`.

| File | Contents |
| --- | --- |
| `matrix.asm` | The program |
| `glyphs.txt` | The Matrix characters, drawn as text |
| `mkglyphs.py` | Turns `glyphs.txt` into `glyphs.asm` |
| `archive-reu/` | Discontinued version for the Ultimate 64 at 48 MHz, with a REU and a turning logo |

## What has been tested

This version has been tested in VICE and in a 6502 simulator. The Ultimate features, setting the clock and the second SID, have only been tested in emulation, not on real hardware.
