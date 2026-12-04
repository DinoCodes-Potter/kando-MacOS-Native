# Sound theme example

Place a manifest at:

`~/Library/Application Support/KandoNative/sound-themes/<theme-id>.json`

The manifest schema is:

```json
{
  "id": "soft",
  "name": "Soft",
  "sounds": {
    "hover": "hover.wav",
    "select": "select.wav",
    "submenu": "submenu.wav",
    "open": "open.wav",
    "close": "close.wav",
    "back": "back.wav"
  }
}
```

Place the referenced audio files in:

`~/Library/Application Support/KandoNative/sound-themes/<theme-id>/`

The engine uses AppKit NSSound for these files. This is the initial native manifest format, not a parser for every upstream Kando sound-theme package.
