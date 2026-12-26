# Stubespiel

Family party games: a native Godot 4.6 app on the TV (`godot/`), phones as controllers in the browser (`controller/`). Contract between them: `docs/protocol.md`.

- Players are a mixed family; the least experienced one sets the bar. One short instruction per screen, no reflexes or game vocabulary needed, readable from the sofa (TV text 32 px or larger at 1920x1080).
- All text is German with Swiss spelling (ss, never ß; real umlauts).
- Games extend `core/game.gd`, live in `godot/games/<id>/<id>.tscn`, and are listed in `core/games.gd`. Use `UI`, `Sfx` and `Room`.
- Every game must finish when a player drops out, never answers, or rejoins mid-round.
- Original games only: no names, characters, art or audio from existing games. Assets must be CC0 or OFL; record each source in `CREDITS.md`.

Run: `/Applications/Godot.app/Contents/MacOS/Godot --path godot`
Headless game test: `... --headless --path godot -- --no-net --bots=4 --bot-speed=20 --autostart=<id> --quit-after-game`
After adding assets or `class_name` scripts: `... --headless --path godot --import`
In shell commands, `unset -f node npm npx` first and put /opt/homebrew/bin on PATH; the profile's node function is broken.
