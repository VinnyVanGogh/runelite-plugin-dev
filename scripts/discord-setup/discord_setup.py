#!/usr/bin/env python3
"""Set up the 'VinnyVanGogh RuneLite Plugins' Discord server through its bot.

Idempotent: every step looks first and creates only what is missing. It never
deletes anything and never edits an existing channel, role or message (the one
exception: an existing channel that sits outside any category is moved under
its category, which is how #bug-reports lands in SUPPORT).

Usage:
    discord_setup.py --dry-run             print what would be created, change nothing
    discord_setup.py                       create the missing pieces, post welcome/rules/pin
    discord_setup.py --write-docs PATH     also write the channel/role id table (Markdown)
    discord_setup.py post-announcement FILE
                                           post FILE's text to #announcements.
                                           Run ONLY after the Board approves.

The bot token is read from DISCORD_PLUGINS_BOT_TOKEN (StayPoint env injection,
scope org:RuneLite). It is never printed, logged or written to a file.
Standard library only, Discord REST API v10.
"""
import argparse
import json
import os
import sys
import time
import urllib.error
import urllib.request

API = "https://discord.com/api/v10"
GUILD_NAME = "VinnyVanGogh RuneLite Plugins"
TOKEN_ENV = "DISCORD_PLUGINS_BOT_TOKEN"
USER_AGENT = "DiscordBot (https://github.com/VinnyVanGogh/runelite-plugin-dev, 1.0)"

SEND_MESSAGES = 1 << 11
TYPE_TEXT, TYPE_CATEGORY = 0, 4

# (category, [channels]); a channel is (name, topic, read_only)
LAYOUT = [
    # All three INFO channels are read-only for @everyone (Board, 2026-11-21).
    ("INFO", [
        ("welcome", "What this server is and where to start.", True),
        ("announcements", "Plugin releases and news.", True),
        ("rules", "Five plain rules.", True),
    ]),
    ("SUPPORT", [
        ("bug-reports", "Paste the report a plugin copies for you.", False),
        ("suggestions", "Ideas for the plugins.", False),
        ("help", "Questions about installing or using a plugin.", False),
    ]),
    ("PLUGINS", [
        ("gim-utilities", "GIM Utilities.", False),
        ("quest-route", "Quest Route.", False),
        ("combat-and-skilling-vitals", "Combat and Skilling Vitals.", False),
        ("player-compare", "Player Compare.", False),
        ("bank-views", "Bank Views.", False),
        ("return-sets", "Return Sets.", False),
        ("build-guard", "Build Guard.", False),
    ]),
    ("GENERAL", [
        ("general", "Anything else.", False),
        ("screenshots", "Show what the plugins look like in game.", False),
    ]),
]

# Staff roles, then one self-assignable role per plugin (same names as channels' plugins).
STAFF_ROLES = ["Moderator", "Tester"]
PLUGIN_ROLES = [
    "GIM Utilities", "Quest Route", "Combat and Skilling Vitals",
    "Player Compare", "Bank Views", "Return Sets", "Build Guard",
]

WELCOME_MARK = "[setup:welcome]"
RULES_MARK = "[setup:rules]"
BUGPIN_MARK = "[setup:bug-pin]"

WELCOME = (
    "**Welcome to VinnyVanGogh RuneLite Plugins!**\n"
    "This is the home of my RuneLite plugins: news, help and bug reports.\n\n"
    "- Found a bug? Use the **Report a bug** button in the plugin's panel. It copies "
    "a report; paste it in <#{bug_reports}>.\n"
    "- Questions: <#{help}>. Ideas: <#{suggestions}>.\n"
    "- Release news lands in <#{announcements}>.\n"
    "- Read <#{rules}> first.\n\n" + WELCOME_MARK
)

RULES = (
    "**Rules**\n"
    "1. Be kind. No harassment or hate.\n"
    "2. No real-world trading and no botting talk.\n"
    "3. No account sharing or asking for logins.\n"
    "4. Bugs go in <#{bug_reports}> with the copied report from the plugin.\n"
    "5. No spam or self-promotion.\n\n" + RULES_MARK
)

BUGPIN = (
    "**How to report a bug**\n"
    "1. In RuneLite, open the plugin's panel and press **Report a bug**. It copies "
    "a report to your clipboard.\n"
    "2. Paste it here (Ctrl+V) and add what you were doing and what you expected.\n"
    "3. One bug per message. If the report is long, attach it as a text file.\n\n"
    "The report holds plugin and RuneLite versions and recent plugin events; "
    "check it before posting and remove anything you do not want public.\n\n" + BUGPIN_MARK
)


class DiscordError(RuntimeError):
    pass


class Client:
    """Minimal Discord REST client. The token never appears in errors or logs."""

    def __init__(self, token):
        self._token = token

    def call(self, method, path, body=None, query=""):
        url = f"{API}{path}{query}"
        data = None if body is None else json.dumps(body).encode()
        for attempt in range(6):
            req = urllib.request.Request(url, data=data, method=method)
            req.add_header("Authorization", f"Bot {self._token}")
            req.add_header("User-Agent", USER_AGENT)
            if data is not None:
                req.add_header("Content-Type", "application/json")
            try:
                with urllib.request.urlopen(req, timeout=30) as resp:
                    raw = resp.read()
                    return json.loads(raw) if raw else None
            except urllib.error.HTTPError as e:
                payload = e.read().decode("utf-8", "replace")
                if e.code == 429 and attempt < 5:
                    try:
                        wait = float(json.loads(payload).get("retry_after", 1))
                    except ValueError:
                        wait = 1.0
                    time.sleep(wait + 0.25)
                    continue
                raise DiscordError(f"{method} {path} -> HTTP {e.code}: {payload[:300]}") from None
        raise DiscordError(f"{method} {path}: rate limited too many times")


class Setup:
    def __init__(self, api, guild_id, dry_run):
        self.api, self.guild_id, self.dry = api, guild_id, dry_run
        self.log = []
        self.channel_ids = {}   # name -> id
        self.role_ids = {}      # name -> id

    def say(self, line):
        self.log.append(line)
        print(line)

    def run(self):
        g = self.guild_id
        me = self.api.call("GET", "/users/@me")
        self.bot_id = me["id"]
        roles = self.api.call("GET", f"/guilds/{g}/roles")
        channels = self.api.call("GET", f"/guilds/{g}/channels")

        for name in STAFF_ROLES + PLUGIN_ROLES:
            existing = next((r for r in roles if r["name"] == name), None)
            if existing:
                self.role_ids[name] = existing["id"]
                self.say(f"role     exists   {name} {existing['id']}")
            elif self.dry:
                self.say(f"role     WOULD    {name}")
            else:
                # Plugin roles are mentionable so testers can be pinged per plugin.
                r = self.api.call("POST", f"/guilds/{g}/roles", {
                    "name": name, "permissions": "0", "mentionable": name in PLUGIN_ROLES,
                })
                self.role_ids[name] = r["id"]
                self.say(f"role     created  {name} {r['id']}")

        for cat_name, chans in LAYOUT:
            cat = next((c for c in channels if c["type"] == TYPE_CATEGORY
                        and c["name"].lower() == cat_name.lower()), None)
            if cat:
                self.say(f"category exists   {cat_name} {cat['id']}")
            elif self.dry:
                self.say(f"category WOULD    {cat_name}")
            else:
                cat = self.api.call("POST", f"/guilds/{g}/channels",
                                    {"name": cat_name, "type": TYPE_CATEGORY})
                channels.append(cat)
                self.say(f"category created  {cat_name} {cat['id']}")
            parent = cat["id"] if cat else None

            for name, topic, read_only in chans:
                # Match by name anywhere in the guild, so an existing channel
                # (#bug-reports) is adopted instead of duplicated.
                ch = next((c for c in channels if c["type"] == TYPE_TEXT and c["name"] == name), None)
                if ch:
                    self.channel_ids[name] = ch["id"]
                    if parent and not ch.get("parent_id") and not self.dry:
                        self.api.call("PATCH", f"/channels/{ch['id']}", {"parent_id": parent})
                        self.say(f"channel  moved    #{name} {ch['id']} -> {cat_name}")
                    else:
                        self.say(f"channel  exists   #{name} {ch['id']}")
                    continue
                if self.dry:
                    self.say(f"channel  WOULD    #{name} in {cat_name}"
                             + (" (read-only)" if read_only else ""))
                    continue
                body = {"name": name, "type": TYPE_TEXT, "topic": topic, "parent_id": parent}
                if read_only:
                    # @everyone's role id equals the guild id.
                    body["permission_overwrites"] = [
                        {"id": g, "type": 0, "allow": "0", "deny": str(SEND_MESSAGES)}]
                ch = self.api.call("POST", f"/guilds/{g}/channels", body)
                channels.append(ch)
                self.channel_ids[name] = ch["id"]
                self.say(f"channel  created  #{name} {ch['id']}")

        self._messages()

    def _ref(self, name):
        return self.channel_ids.get(name, "0")

    def _messages(self):
        fmt = {
            "bug_reports": self._ref("bug-reports"), "help": self._ref("help"),
            "suggestions": self._ref("suggestions"),
            "announcements": self._ref("announcements"), "rules": self._ref("rules"),
        }
        self._post_once("welcome", WELCOME.format(**fmt), WELCOME_MARK, pin=False)
        self._post_once("rules", RULES.format(**fmt), RULES_MARK, pin=False)
        self._post_once("bug-reports", BUGPIN, BUGPIN_MARK, pin=True)

    def _post_once(self, channel, text, mark, pin):
        cid = self.channel_ids.get(channel)
        if not cid:
            self.say(f"message  WOULD    #{channel} ({mark})")
            return
        recent = self.api.call("GET", f"/channels/{cid}/messages", query="?limit=100")
        mine = next((m for m in recent
                     if m["author"]["id"] == self.bot_id and mark in m["content"]), None)
        if mine:
            self.say(f"message  exists   #{channel} {mine['id']}")
            return
        if self.dry:
            self.say(f"message  WOULD    #{channel} ({mark})")
            return
        m = self.api.call("POST", f"/channels/{cid}/messages", {
            "content": text, "allowed_mentions": {"parse": []}})
        self.say(f"message  posted   #{channel} {m['id']}")
        if pin:
            self.api.call("PUT", f"/channels/{cid}/pins/{m['id']}")
            self.say(f"message  pinned   #{channel} {m['id']}")

    def docs(self):
        lines = [
            "# Discord server: VinnyVanGogh RuneLite Plugins", "",
            "Generated by `scripts/discord-setup/discord_setup.py --write-docs`. "
            "Ids are public identifiers, not secrets. The bot token is never stored here.", "",
            f"Guild id: `{self.guild_id}`", "", "## Channels", "",
            "| Category | Channel | Id |", "|---|---|---|",
        ]
        for cat, chans in LAYOUT:
            for name, _, _ in chans:
                lines.append(f"| {cat} | #{name} | `{self.channel_ids.get(name, '?')}` |")
        lines += ["", "## Roles", "", "| Role | Id |", "|---|---|"]
        for r in STAFF_ROLES + PLUGIN_ROLES:
            lines.append(f"| {r} | `{self.role_ids.get(r, '?')}` |")
        return "\n".join(lines) + "\n"


def find_guild(api, explicit):
    if explicit:
        return explicit
    guilds = api.call("GET", "/users/@me/guilds")
    hits = [x for x in guilds if x["name"] == GUILD_NAME]
    if len(hits) != 1:
        raise DiscordError(
            f"expected exactly one guild named {GUILD_NAME!r}, found {len(hits)}; pass --guild-id")
    return hits[0]["id"]


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("--dry-run", action="store_true")
    p.add_argument("--guild-id")
    p.add_argument("--write-docs", metavar="PATH")
    sub = p.add_subparsers(dest="cmd")
    a = sub.add_parser("post-announcement")
    a.add_argument("file")
    args = p.parse_args(argv)

    token = os.environ.get(TOKEN_ENV)
    if not token:
        print(f"{TOKEN_ENV} is not set (needs StayPoint env injection, scope org:RuneLite)",
              file=sys.stderr)
        return 2
    api = Client(token)
    try:
        guild = find_guild(api, args.guild_id)
        if args.cmd == "post-announcement":
            chans = api.call("GET", f"/guilds/{guild}/channels")
            ch = next((c for c in chans if c["name"] == "announcements"), None)
            if not ch:
                raise DiscordError("#announcements not found; run setup first")
            with open(args.file, encoding="utf-8") as f:
                text = f.read().strip()
            m = api.call("POST", f"/channels/{ch['id']}/messages", {
                "content": text, "allowed_mentions": {"parse": []}})
            print(f"posted to #announcements {m['id']}")
            return 0
        s = Setup(api, guild, args.dry_run)
        s.run()
        if args.write_docs and not args.dry_run:
            with open(args.write_docs, "w", encoding="utf-8") as f:
                f.write(s.docs())
            print(f"wrote {args.write_docs}")
    except DiscordError as e:
        print(f"error: {e}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
