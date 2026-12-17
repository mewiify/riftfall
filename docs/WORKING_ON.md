# Working on

Add a line **before** you start a task, on your branch, and push it right away.
Remove it when the PR merges. If you see a claim on what you need, talk to
that person first.

| Who | Branch | Area | Files or folders claimed | Since |
|---|---|---|---|---|
| XCreativeNameX | `xcreativenamex/afk-rewards` | AFK rewards, server side only | `src/shared/Progression/Afk.luau` (new), `Config.luau`, `Rules.luau`, `src/server/PlayerData.luau`, `HubService.server.luau`, `BattleService.server.luau` | 2026-12-16 |
| Earl (Claude, settings/audio thread) | `earl/audio-settings` | Settings window, music, sound effects | `src/client/Sound.luau`, `Settings.luau`, `SettingsUI.client.luau`, `AudioDirector.client.luau` (all new); `src/server/SettingsService.server.luau` (new); settings button handler only in `BattleUI.client.luau`; one TEMPLATE line (`settings`) in `PlayerData.luau`; hub gear handler in `src/client/HubView/init.luau`; volume routing in `SummonResults/Score.luau` and `ArrivalAudio.luau` | 2026-12-17 |
