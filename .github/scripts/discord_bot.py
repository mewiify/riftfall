"""Riftfall Updates Discord bot.

Run by .github/workflows/discord-updates.yml on pushes to main, pull request
events, reviews and issue comments. It talks to Discord's REST API with a bot
token, so nothing has to stay online.

It posts into the server's existing channels, matched by name (see CHANNELS
below). The only channel it may create is OWN_CHANNEL (#bot-updates), and only
if the bot has Manage Channels. Kinds:

  dev-log        (#bot-updates) merges into main that match no area. Combat,
                 campaign, economy and progression changes go to those
                 channels instead; see AREAS.
  pull-requests  (#bot-updates) PR opened, ready, reopened, merged, closed; reviews
  handoffs       (#priorities) new comments on the handoff issue (#6)

A kind with no matching channel is skipped. If nothing matches at all, the
run fails and prints the server's channel names.

Env:
  DISCORD_BOT_TOKEN  (secret) bot token. Missing = skip quietly.
  DISCORD_GUILD_ID   (optional) server id; only needed if the bot is in
                     more than one server.
  GITHUB_EVENT_NAME, GITHUB_EVENT_PATH  set by GitHub Actions.
Standard library only.
"""

import json
import os
import random
import sys
import time
import urllib.error
import urllib.request

API = os.environ.get("DISCORD_API", "https://discord.com/api/v10")
# Riftfall server id: skips a lookup call on every run (fewer rate limits).
DEFAULT_GUILD_ID = "1581948259801239646"
HANDOFF_ISSUE = int(os.environ.get("HANDOFF_ISSUE", "6"))
# Kind -> channel names to look for, best first. A channel matches if its name
# equals one of these, or failing that, contains one (so emoji prefixes are
# fine). Edit to match the server. Never add STAFF channels or dev-chat here
# (Earl: the bot must not post in dev-chat or milestones).

# If the bot's own channel is missing, the bot tries to create it inside this
# category (needs the Manage Channels permission; otherwise it is skipped).
OWN_CHANNEL = "bot-updates"
OWN_CATEGORY = "development"
CHANNELS = {
    "dev-log": ["bot-updates"],
    "pull-requests": ["bot-updates"],
    "handoffs": ["priorities"],
    "combat": ["combat"],
    "economy": ["economy"],
    "progression": ["progression"],
    "campaign": ["campaign"],
}

# Merges into main are routed by the files each commit touches. First matching
# prefix wins per file; a commit touching several areas posts in each. Commits
# that touch none of these go to the dev-log channel.
AREAS = [
    ("src/shared/Combat/", "combat"),
    ("src/server/BattleService", "combat"),
    ("src/client/BattleUI", "combat"),
    ("src/client/Keywords", "combat"),
    ("src/shared/Progression/Campaign", "campaign"),
    ("src/client/Battlefields/", "campaign"),
    ("src/shared/Progression/Config", "economy"),
    ("src/client/SummonResults/", "economy"),
    ("src/shared/Progression/", "progression"),
    ("src/server/PlayerData", "progression"),
]


def areas_for(commit):
    files = (commit.get("added") or []) + (commit.get("modified") or []) + (commit.get("removed") or [])
    found = []
    for f in files:
        area = next((a for prefix, a in AREAS if f.startswith(prefix)), None)
        if area and area not in found:
            found.append(area)
    return found or ["dev-log"]

EMBER, RIFT, GREEN, GREY, RED, GOLD = 15105570, 10181046, 3066993, 9807270, 15158332, 15844367


def clip(text, n):
    text = text or ""
    return text if len(text) <= n else text[:n] + "…"


class Discord:
    def __init__(self, token):
        self.token = token

    def try_call(self, method, path, body=None):
        """Like call, but returns None instead of stopping on an error."""
        try:
            return self.call(method, path, body)
        except SystemExit as e:
            print(f"Skipped: {e}")
            return None

    def call(self, method, path, body=None, attempts=5):
        data = json.dumps(body).encode() if body is not None else None
        for attempt in range(1, attempts + 1):
            req = urllib.request.Request(API + path, data=data, method=method)
            req.add_header("Authorization", "Bot " + self.token)
            req.add_header("User-Agent", "DiscordBot (https://github.com/mewiify/riftfall, 1.0)")
            if data is not None:
                req.add_header("Content-Type", "application/json")
            try:
                with urllib.request.urlopen(req, timeout=20) as r:
                    raw = r.read()
                    return json.loads(raw) if raw else None
            except urllib.error.HTTPError as e:
                raw = e.read()
                if e.code == 429 and attempt < attempts:
                    try:
                        wait = float(json.loads(raw or b"{}").get("retry_after", 0))
                    except ValueError:
                        wait = 0
                    wait = max(wait, float(e.headers.get("Retry-After") or 0), 1.0)
                    wait = min(wait, 30) + random.uniform(0.2, 1.0) * attempt
                    print(f"Rate limited on {method} {path}, retrying in {wait:.1f}s ({attempt}/{attempts}).")
                    time.sleep(wait)
                    continue
                detail = raw.decode(errors="replace")[:300]
                sys.exit(f"Discord API {method} {path} failed: {e.code} {detail}")

    def guild_id(self):
        gid = os.environ.get("DISCORD_GUILD_ID", "").strip() or DEFAULT_GUILD_ID
        if gid:
            return gid
        guilds = self.call("GET", "/users/@me/guilds") or []
        print("Bot is in: " + ", ".join(f"{g['name']} ({g['id']})" for g in guilds))
        if not guilds:
            sys.exit("The bot is not in any server yet. Invite it first (docs/DISCORD.md).")
        if len(guilds) == 1:
            return guilds[0]["id"]
        named = [g for g in guilds if "riftfall" in g["name"].lower()]
        if len(named) == 1:
            return named[0]["id"]
        sys.exit("The bot is in several servers; set the DISCORD_GUILD_ID secret.")

    def channels(self, gid):
        """Match existing text channels by name. Returns {kind: id}. Never creates."""
        allch = self.call("GET", f"/guilds/{gid}/channels") or []
        text = [c for c in allch if c["type"] in (0, 5)]
        if not any(OWN_CHANNEL in c["name"] for c in text):
            cat = next((c for c in allch if c["type"] == 4 and OWN_CATEGORY in c["name"].lower()), None)
            made = self.try_call("POST", f"/guilds/{gid}/channels", {
                "name": OWN_CHANNEL, "type": 0, "parent_id": cat["id"] if cat else None,
                "topic": "Automatic updates from the Riftfall GitHub repo."})
            if made:
                print(f"Created #{OWN_CHANNEL}.")
                text.append(made)
        found = {}
        for kind, names in CHANNELS.items():
            ch = next((c for n in names for c in text if c["name"] == n), None) \
                or next((c for n in names for c in text if n in c["name"]), None)
            if ch:
                found[kind] = ch["id"]
        if not found:
            sys.exit("No matching channel. Server channels: "
                     + ", ".join("#" + c["name"] for c in text)
                     + ". Edit CHANNELS in .github/scripts/discord_bot.py.")
        missing = [k for k in CHANNELS if k not in found]
        if missing:
            print("No channel found for: " + ", ".join(missing) + " (those posts are skipped).")
        return found

    def post(self, channel_id, embed):
        self.call("POST", f"/channels/{channel_id}/messages",
                  {"embeds": [embed], "allowed_mentions": {"parse": []}})


def embed(title, url, desc, color, sender):
    return {
        "title": clip(title, 250),
        "url": url,
        "description": clip(desc, 3500),
        "color": color,
        "author": {"name": sender.get("login", "someone"), "icon_url": sender.get("avatar_url")},
        "timestamp": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
    }


def build(event_name, ev):
    """Return a list of (kind, embed); empty to skip."""
    sender = ev.get("sender") or {}

    if event_name == "push":
        commits = ev.get("commits") or []
        groups = {}
        for c in commits:
            for area in areas_for(c):
                groups.setdefault(area, []).append(c)
        posts = []
        for area, cs in groups.items():
            lines = [
                f"• [`{c['id'][:7]}`]({c['url']}) {clip(c['message'].splitlines()[0], 90)}"
                f" — {(c.get('author') or {}).get('name', 'someone')}"
                for c in cs[:10]
            ]
            if len(cs) > 10:
                lines.append(f"…and {len(cs) - 10} more")
            s = "" if len(cs) == 1 else "s"
            label = "main updated" if area == "dev-log" else f"{area.title()} update"
            posts.append((area, embed(f"{label} ({len(cs)} commit{s})", ev.get("compare"),
                                      "\n".join(lines), EMBER, sender)))
        return posts

    if event_name == "pull_request":
        p, action = ev["pull_request"], ev.get("action")
        if action == "closed":
            label, color = ("Merged", GREEN) if p.get("merged") else ("Closed", GREY)
        elif action == "ready_for_review":
            label, color = "Ready for review", RIFT
        elif action == "reopened":
            label, color = "Reopened", RIFT
        elif p.get("draft"):
            label, color = "Draft opened", GREY
        else:
            label, color = "Opened", RIFT
        desc = f"**{p['head']['ref']}** → **{p['base']['ref']}**\n{clip(p.get('body'), 600)}"
        return [("pull-requests", embed(f"{label}: #{p['number']} {p['title']}", p["html_url"], desc, color, sender))]

    if event_name == "pull_request_review":
        r, p = ev["review"], ev["pull_request"]
        state, body = r.get("state"), r.get("body") or ""
        if state == "commented" and not body:
            return []
        label, color = {"approved": ("Approved", GREEN),
                        "changes_requested": ("Changes requested", RED)}.get(state, ("Review comment", GREY))
        return [("pull-requests", embed(f"{label}: #{p['number']} {p['title']}", r.get("html_url"),
                                        clip(body, 800), color, sender))]

    if event_name == "issue_comment":
        issue, c = ev["issue"], ev["comment"]
        if issue.get("number") != HANDOFF_ISSUE or issue.get("pull_request"):
            return []
        return [("handoffs", embed(f"New handoff from {c['user']['login']}", c["html_url"],
                                   clip(c.get("body"), 3000), GOLD, sender))]

    return []


def main():
    token = os.environ.get("DISCORD_BOT_TOKEN", "").strip()
    if not token:
        print("DISCORD_BOT_TOKEN not set, skipping.")
        return
    with open(os.environ["GITHUB_EVENT_PATH"], encoding="utf-8") as f:
        ev = json.load(f)
    posts = build(os.environ.get("GITHUB_EVENT_NAME", ""), ev)
    if not posts:
        print("Nothing to post for this event.")
        return
    bot = Discord(token)
    ids = bot.channels(bot.guild_id())
    for kind, msg in posts:
        if kind not in ids:
            continue
        bot.post(ids[kind], msg)
        print(f"Posted {kind} update.")


if __name__ == "__main__":
    main()
