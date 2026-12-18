# Discord updates bot

The **Riftfall Updates** bot posts repo activity to the Riftfall Discord.
Code: `.github/scripts/discord_bot.py`, run by
`.github/workflows/discord-updates.yml` on pushes to `main`, pull request
events, reviews and issue comments. It uses Discord's
REST API from GitHub Actions, so nothing has to stay running anywhere. (That
also means the bot shows as offline in the member list. That's normal.)

The bot posts into the server's existing channels, found by
name (list in `CHANNELS` at the top of the script). A kind with no match is
skipped; if nothing matches, the run fails and its log lists the server's
channel names.

| Channel | What gets posted |
|---|---|
| #combat | Merges touching `src/shared/Combat/`, `BattleService`, `BattleUI`, `Keywords` |
| #campaign | Merges touching `Progression/Campaign`, `client/Battlefields/` |
| #economy | Merges touching `Progression/Config`, `client/SummonResults/` |
| #progression | Merges touching the rest of `src/shared/Progression/`, `PlayerData` |
| #bot-updates | Other merges into `main`; PR opened, ready, reopened, merged, closed; reviews |
| #priorities | New comments on the handoff issue (#6) |

A commit that touches several areas posts in each. The routing lives in
`AREAS` and `CHANNELS` at the top of `.github/scripts/discord_bot.py`.
Nothing posts in STAFF channels, #dev-chat or #milestones (Earl's rule).
If #bot-updates is missing, the bot tries to create it under DEVELOPMENT. That
needs Manage Channels, which the invite link below does not grant, so normally
you make the channel by hand. This is the only channel it ever creates.

Messages never ping `@everyone`, `@here`, roles or users.

## Roadmap post (#roadmap)

One message in the roadmap channel shows progress for each phase of the
progress checklist page, the current phase's next tasks, and link buttons
(full roadmap page, GitHub, handoffs). The bot edits that same message
instead of posting new ones; pin it once by hand.

- Code: `.github/scripts/roadmap.py`, workflow `.github/workflows/discord-roadmap.yml`
  (run by workflow dispatch with a `snapshot` input).
- A scheduled Claude task reads the page's `tasks.json` and `status` data,
  runs `roadmap.py snapshot`, and dispatches the workflow when the numbers
  change. GitHub Actions can't read the page's data itself.
- The "Open full roadmap" button only works for people the page is shared with.

## Setup (Earl, once)

1. https://discord.com/developers/applications > **New Application**, name it
   "Riftfall Updates".
2. **Bot** tab > **Reset Token** > copy it. Treat it like a password.
3. GitHub: **mewiify/riftfall > Settings > Secrets and variables > Actions >
   New repository secret**, name `DISCORD_BOT_TOKEN`, paste the token.
4. **OAuth2** tab, copy the **Client ID**, then open this link with that ID
   and pick the Riftfall server:
   `https://discord.com/oauth2/authorize?client_id=CLIENT_ID&scope=bot&permissions=84992`
   (permissions: View Channels, Send Messages, Embed Links, Read Message History).
5. Done. The next push, PR or handoff comment posts.

If the bot is ever in more than one server, add a `DISCORD_GUILD_ID` secret
with the Riftfall server's ID.

## Rules

- The bot token lives only in the repo secret. Never put it in code, a
  commit, an issue or a chat. If it leaks, press **Reset Token** in the
  Developer Portal and update the secret.
- Branch pushes are not posted, only `main`, so #bot-updates stays readable.
