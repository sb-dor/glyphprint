# Testing on real printers

The package has been tested with unit and golden tests only, not on hardware.
This checklist is for the first real-printer runs. Copy the tables into an
issue or a notes file and fill them in.

## Setup

- Send the receipts from `example/glyphprint_example.dart` (`ru`, `kk`, `uz`, `tg`)
  through your own transport. Preview them first with
  `dart run tool/preview.dart --paper 58 --out preview.pbm`.
- Run each test on 58 mm and 80 mm paper, over Classic Bluetooth and BLE (and
  TCP or USB if you have them).
- On BLE and other small-buffer links send with `sendInChunks`; start with
  chunk size 20 to 180 and a pause of 0 to 20 ms, and write down what worked.
- If the printer ignores the receipt, prints garbage or misbehaves (some
  MPT-II / PP583E class models start in a GB18030 mode and need it
  cancelled), repeat with `cancelChineseMode: true`. If a stray character
  prints at the top, repeat with it off.

## Checks

| # | Check | What to look for |
|---|-------|------------------|
| 1 | One Russian line, for example `Хлеб белый ёЁ №1 ₽` | All letters present, `в` at x-height, no stray characters |
| 2 | One Kazakh line: `Әә ҒғҚқ Ңң Өө Ұұ Үү Һһ Іі` | Every special letter drawn, none replaced by `?` |
| 3 | One Uzbek line: `Oʻzbekiston, Gʻoya, maʼno ₸ ₼ ₴` | `ʻ` and `ʼ` visible and different |
| 4 | Example receipt (`ru`, `kk`, `uz`, `tg`) | Columns line up, no wrapped numbers on 80 mm |
| 5 | 300-item receipt (600 rows at 80 mm is about 43 KB; this is several times more) | Complete, no dropped or repeated bands, no garbage at the end |
| 6 | Density check: a receipt with large solid areas (the bold total rows) | No fading, no stripes between bands (rows 128, 256, ...) |
| 7 | Cut and feed | Paper cut after the last line, text not cut off |
| 8 | 58 mm with large numbers (price of 5 or more digits) | Item and total rows stay on one line (the indent shrinks); note how it looks |
| 9 | Sales slip (`--layout slip`) with a logo: a solid dark logo and the scaled shop name | Logo density even, no fading or stripes, no gap between the logo and the name; note the printer's density setting |
| 10 | QR code on the slip, scanned with a phone camera at normal distance, on 58 mm and 80 mm | Scans to the exact link; if it fails, note paper, density and the distance that works |
| 11 | Adapter, Classic on Android (`PrintBluetoothThermalTransport`): print any receipt | One blank line (about 3-4 mm) at the top is expected (the plugin's leading line feed); nothing else extra, no garbage, no frozen UI on the 300-item receipt; note the `settleDelay` that keeps the last lines |
| 12 | Adapter, BLE (`FlutterBluePlusTransport`): the 300-item receipt, write with and without response if the printer offers both | Complete to the last line with the default `drainDelay`; if the tail is lost raise `drainDelay` and `withoutResponsePause`, and note the values that work and the negotiated MTU |

## What to record

| Field | Value |
|-------|-------|
| Printer model and firmware | |
| Paper width (58 / 80 mm) | |
| Connection (Classic / BLE / TCP / USB) and package used | |
| Chunk size and pause (if chunked); `drainDelay` / `settleDelay` (adapters) | |
| `cancelChineseMode` (on / off) | |
| Checks 1 to 12: pass / fail and notes | |
| Print time for the 300-item receipt | |
| Density setting on the printer, if any | |
| Photo of the result | |
