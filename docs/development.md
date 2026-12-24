# Developing Cooldown Bazaar

Status: 2026-12-24.

## Tools

| Tool | For | Install |
|---|---|---|
| Git | everything | clone next to Uplink, for example `C:\Users\<you>\Documents\WoW Forever\cooldown-bazaar` |
| Lua 5.1 + LuaRocks | addon tests (WoW runs Lua 5.1) | `pip install hererocks`, then `hererocks .lua "--lua=5.1" "--luarocks=latest"` |
| busted | addon specs | `.lua/bin/luarocks install busted` |
| luacheck | lint, WoW globals in `.luacheckrc` | `.lua/bin/luarocks install luacheck` |
| StyLua 2.x | formatting (`stylua.toml`) | `cargo install stylua` or the pre-commit hook |
| pre-commit | git hooks | `pip install pre-commit`, then `pre-commit install` |
| Node.js 22 | only for the npm scripts | nodejs.org or nvm |
| WoW Forever client | in-game testing | `C:\Program Files (x86)\World of Warcraft\_forever_` |

### Windows notes

- In PowerShell, quote hererocks' flags (`"--lua=5.1"`): unquoted `-l5.1` is split into `-l5` and `.1`.
- If LuaRocks fails with "couldn't run install.bat", the environment variable `NoDefaultCurrentDirectoryInExePath` is set (Claude Code sets it). Clear it for that shell (`Remove-Item Env:NoDefaultCurrentDirectoryInExePath`) and run hererocks again.
- pre-commit's luacheck hook needs `luarocks` on `PATH`: run hooks from a shell where `.lua\bin\activate.ps1` ran. The StyLua hook builds StyLua with cargo the first time (the prebuilt `stylua-github` hook has no Windows download for v2.1.0).
- On Windows the tools are `.lua\bin\busted.bat` and `.lua\bin\luacheck.bat`. Activate the env with `.lua\bin\activate.ps1` to use plain `busted` and `luacheck`.

## Everyday loop

```
busted                    # specs in addon/tests
luacheck addon
npm run addon:deploy      # copy into the game, then /reload
```

`npm run addon:link` installs a junction instead, so edits show up on `/reload` without deploying; the checked-out branch is then what WoW loads. Set `COOLDOWNBAZAAR_WOW_PATH` or pass `-WowPath` if the game isn't in the default folder.

- `/reload` picks up everything on Forever: Lua files, new files, `.toc` changes and a newly installed addon.
- SavedVariables are written on `/reload`, logout or a clean exit. Never edit them while the game runs.
- `## Interface:` must match the client (`/dump select(4, GetBuildInfo())`), currently `16001`.

## Testing with two players

Bookings need two accounts on the same realm and faction, each with the addon. `/cdb who` lists who the presence channel sees, `/cdb sync` looks again and resends what is waiting, `/cdb cooldowns` prints what the game says about our cooldowns, `/cdb debug` prints dropped messages.

1. Both type `/reload`, then `/cdb who`: each should see the other.
2. Player A opens `/cdb`, My stall, New offer. It should appear in B's Market.
3. B requests a slot, A presses Offer this, B accepts.
4. Log one player out, take a step on the other side, log back in: the step should arrive.

## Tests

Specs load the files the `.toc` lists with `addon/tests/mock/wow.lua`. It fakes the WoW API calls the addon uses, and `world()` runs several simulated players who can whisper each other. `mock/frames.lua` fakes frames strictly: an unknown method or a bad anchor fails the test. Extend the mocks rather than special-casing tests in the addon. They encode what we believe about the client; only the game proves it.

To look at the window without the game, run `lua addon/tests/render.lua > preview.html` and open the file. Fonts and text widths are estimates.
