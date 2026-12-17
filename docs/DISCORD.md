# Discord updates

`.github/workflows/discord-updates.yml` posts repo activity to the Riftfall
Discord server. No bot to host: GitHub Actions sends each message to a
Discord channel webhook.

| Channel | Repo secret | What gets posted |
|---|---|---|
| #dev-log | `DISCORD_WEBHOOK_DEVLOG` | Every push or merge into `main`, one line per commit |
| #pull-requests | `DISCORD_WEBHOOK_PRS` | PR opened, ready for review, reopened, merged, closed; reviews (approved, changes requested, comments with text) |
| #handoffs | `DISCORD_WEBHOOK_HANDOFFS` | New comments on the handoff issue (#6) |

If a secret is missing, that channel is skipped and nothing fails.
Messages never ping `@everyone`, `@here`, roles or users.

## Setup (Earl, once)

1. In Discord, for each channel: **Edit Channel > Integrations > Webhooks >
   New Webhook**, name it "Riftfall Updates", then **Copy Webhook URL**.
2. On GitHub: **mewiify/riftfall > Settings > Secrets and variables > Actions >
   New repository secret**. Add one secret per channel using the names above,
   pasting the webhook URL as the value.
3. Done. The next push, PR or handoff comment posts automatically. To test,
   post a comment on issue #6 or merge any PR.

## Rules

- Webhook URLs are secrets. Never put one in code, a commit, an issue or Discord
  chat. Anyone with the URL can post as the bot. If one leaks, delete the
  webhook in Discord and make a new one.
- To change channels later, just replace the secret's value.
- Branch pushes are not posted, only `main`, to keep #dev-log readable.
