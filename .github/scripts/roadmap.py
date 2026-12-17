"""Riftfall roadmap post for Discord.

Two jobs:

  snapshot  python3 roadmap.py snapshot TASKS.json STATUS.jsonl > snapshot.json
            Builds a small summary from the progress checklist page's
            tasks.json and its status documents (one JSON object per line,
            {"id":..., "data":{"done":...}}). Run by Claude, which can read
            the page's data.

  post      python3 roadmap.py post   (env ROADMAP_SNAPSHOT = snapshot JSON)
            Run by .github/workflows/discord-roadmap.yml. Finds the roadmap
            channel and edits the bot's existing roadmap message, or posts a
            new one if there is none. Needs DISCORD_BOT_TOKEN.
"""

import json
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from discord_bot import Discord, clip  # noqa: E402

PAGE_URL = "https://claude.ai/artifact/SjHHEp3ZdkmvwECvuMC1ny"
REPO_URL = "https://github.com/mewiify/riftfall"
CHANNEL_NAMES = ["roadmap"]
TITLE = "Riftfall Roadmap"
PHASES = [
    ("f", "Already in the game"),
    ("0", "Phase 0: Secure the base"),
    ("1", "Phase 1: Prove the fun"),
    ("2", "Phase 2: Make the beta complete"),
    ("3", "Phase 3: Run the public beta"),
    ("4", "Phase 4: Build the full launch"),
    ("5", "Phase 5: Live PvP update"),
    ("6", "Phase 6: Later updates"),
]
LAUNCH, BETA = "f01234", "f0123"
RIFT = 10181046


def pct(done, total):
    return round(100 * done / total) if total else 0


def bar(p, width=12):
    filled = round(p * width / 100)
    return "▰" * filled + "▱" * (width - filled)


# ---------- snapshot ----------

def snapshot(tasks_path, status_path):
    with open(tasks_path, encoding="utf-8") as f:
        tasks = json.load(f)
    done = set()
    with open(status_path, encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if line:
                doc = json.loads(line)
                if (doc.get("data") or {}).get("done"):
                    done.add(doc["id"])

    def points(ts, only_done=False):
        return sum(t.get("effort", 0) for t in ts if not only_done or t["id"] in done)

    phases = []
    for key, name in PHASES:
        ts = [t for t in tasks if t.get("phase") == key]
        if not ts:
            continue
        phases.append({
            "key": key, "name": name,
            "tasks_done": sum(t["id"] in done for t in ts), "tasks": len(ts),
            "pct": pct(points(ts, True), points(ts)),
            "next": [t["title"] for t in ts if t["id"] not in done][:3],
        })
    sel = lambda keys: [t for t in tasks if t.get("phase") in keys]
    return {
        "launch_pct": pct(points(sel(LAUNCH), True), points(sel(LAUNCH))),
        "beta_pct": pct(points(sel(BETA), True), points(sel(BETA))),
        "phases": phases,
        "at": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
    }


# ---------- post ----------

def message(snap):
    fields, current = [], None
    for ph in snap["phases"]:
        if current is None and ph["key"] != "f" and ph["pct"] < 100:
            current = ph["key"]
        value = f"{bar(ph['pct'])} **{ph['pct']}%** · {ph['tasks_done']}/{ph['tasks']} tasks"
        if ph["key"] == current and ph["next"]:
            value += "\n**Up next:** " + ", ".join(ph["next"])
        name = ("▶ " if ph["key"] == current else "") + ph["name"]
        fields.append({"name": clip(name, 250), "value": clip(value, 1000), "inline": False})
    embed = {
        "title": TITLE,
        "url": PAGE_URL,
        "description": f"**Beta:** {bar(snap['beta_pct'])} {snap['beta_pct']}%\n"
                       f"**Launch:** {bar(snap['launch_pct'])} {snap['launch_pct']}%",
        "color": RIFT,
        "fields": fields,
        "footer": {"text": "Updates itself when tasks are ticked"},
        "timestamp": snap.get("at"),
    }
    buttons = [
        {"type": 2, "style": 5, "label": "Open full roadmap", "url": PAGE_URL},
        {"type": 2, "style": 5, "label": "GitHub", "url": REPO_URL},
        {"type": 2, "style": 5, "label": "Handoffs", "url": REPO_URL + "/issues/6"},
    ]
    return {"embeds": [embed], "components": [{"type": 1, "components": buttons}],
            "allowed_mentions": {"parse": []}}


def post():
    token = os.environ.get("DISCORD_BOT_TOKEN", "").strip()
    if not token:
        print("DISCORD_BOT_TOKEN not set, skipping.")
        return
    snap = json.loads(os.environ["ROADMAP_SNAPSHOT"])
    bot = Discord(token)
    gid = bot.guild_id()
    allch = bot.call("GET", f"/guilds/{gid}/channels") or []
    print(f"Server {gid} has {len(allch)} channels the bot can see.")
    text = [c for c in allch if c["type"] in (0, 5)]
    ch = next((c for n in CHANNEL_NAMES for c in text if c["name"] == n), None) \
        or next((c for n in CHANNEL_NAMES for c in text if n in c["name"]), None)
    if ch is None:
        sys.exit("No roadmap channel. Server channels: " + ", ".join("#" + c["name"] for c in text))
    me = bot.call("GET", "/users/@me")["id"]
    recent = bot.call("GET", f"/channels/{ch['id']}/messages?limit=50") or []
    mine = next((m for m in recent if m["author"]["id"] == me
                 and any(e.get("title") == TITLE for e in m.get("embeds", []))), None)
    body = message(snap)
    if mine:
        bot.call("PATCH", f"/channels/{ch['id']}/messages/{mine['id']}", body)
        print("Updated the roadmap post.")
    else:
        bot.call("POST", f"/channels/{ch['id']}/messages", body)
        print("Posted a new roadmap post.")


if __name__ == "__main__":
    if len(sys.argv) >= 2 and sys.argv[1] == "snapshot":
        json.dump(snapshot(sys.argv[2], sys.argv[3]), sys.stdout)
    elif len(sys.argv) >= 2 and sys.argv[1] == "post":
        post()
    else:
        sys.exit(__doc__)
