import io
import contextlib
import unittest

import discord_setup as ds


class FakeApi:
    """In-memory Discord guild. Records every call so tests can assert on writes."""

    def __init__(self, channels=None):
        self.calls = []
        self.n = 100
        self.roles = []
        self.channels = list(channels or [])
        self.messages = {}

    def _id(self):
        self.n += 1
        return str(self.n)

    def call(self, method, path, body=None, query=""):
        self.calls.append((method, path))
        if path == "/users/@me":
            return {"id": "bot"}
        if path == "/users/@me/guilds":
            return [{"id": "G", "name": ds.GUILD_NAME}]
        if path == "/guilds/G/roles" and method == "GET":
            return list(self.roles)
        if path == "/guilds/G/roles":
            r = {"id": self._id(), "name": body["name"]}
            self.roles.append(r)
            return r
        if path == "/guilds/G/channels" and method == "GET":
            return list(self.channels)
        if path == "/guilds/G/channels":
            c = {"id": self._id(), "name": body["name"], "type": body["type"],
                 "parent_id": body.get("parent_id"), "body": body}
            self.channels.append(c)
            return c
        if path.startswith("/channels/") and path.endswith("/messages"):
            cid = path.split("/")[2]
            if method == "GET":
                return list(self.messages.get(cid, []))
            m = {"id": self._id(), "author": {"id": "bot"}, "content": body["content"]}
            self.messages.setdefault(cid, []).append(m)
            return m
        if method in ("PUT", "PATCH"):
            for c in self.channels:
                if path == f"/channels/{c['id']}" and method == "PATCH":
                    c["parent_id"] = body["parent_id"]
            return None
        raise AssertionError(f"unexpected {method} {path}")


def run(api, dry=False):
    s = ds.Setup(api, "G", dry)
    with contextlib.redirect_stdout(io.StringIO()):
        s.run()
    return s


class SetupTest(unittest.TestCase):
    def test_second_run_writes_nothing(self):
        api = FakeApi()
        run(api)
        api.calls.clear()
        run(api)
        writes = [c for c in api.calls if c[0] != "GET"]
        self.assertEqual(writes, [])

    def test_dry_run_writes_nothing(self):
        api = FakeApi()
        run(api, dry=True)
        self.assertEqual([c for c in api.calls if c[0] != "GET"], [])

    def test_never_deletes(self):
        api = FakeApi()
        run(api)
        self.assertNotIn("DELETE", {c[0] for c in api.calls})

    def test_existing_bug_reports_adopted_and_moved(self):
        api = FakeApi([{"id": "7", "name": "bug-reports", "type": 0, "parent_id": None}])
        s = run(api)
        self.assertEqual(s.channel_ids["bug-reports"], "7")
        self.assertEqual(len([c for c in api.channels if c["name"] == "bug-reports"]), 1)
        support = next(c for c in api.channels if c["name"] == "SUPPORT")
        self.assertEqual(api.channels[0]["parent_id"], support["id"])

    def test_info_channels_read_only_and_others_not(self):
        api = FakeApi()
        run(api)
        for name in ("welcome", "announcements", "rules"):
            ch = next(c for c in api.channels if c["name"] == name)
            self.assertEqual(ch["body"]["permission_overwrites"][0]["id"], "G", name)
            self.assertEqual(ch["body"]["permission_overwrites"][0]["deny"],
                             str(ds.SEND_MESSAGES), name)
        for name in ("general", "help", "bug-reports", "suggestions"):
            ch = next(c for c in api.channels if c["name"] == name)
            self.assertNotIn("permission_overwrites", ch.get("body", {}), name)

    def test_layout_and_roles_complete(self):
        api = FakeApi()
        run(api)
        names = {c["name"] for c in api.channels}
        for _, chans in ds.LAYOUT:
            for n, _, _ in chans:
                self.assertIn(n, names)
        self.assertEqual({r["name"] for r in api.roles},
                         set(ds.STAFF_ROLES + ds.PLUGIN_ROLES))

    def test_announcement_never_posted_by_setup(self):
        api = FakeApi()
        run(api)
        ann = next(c for c in api.channels if c["name"] == "announcements")
        self.assertEqual(api.messages.get(ann["id"], []), [])

    def test_bug_pin_pinned(self):
        api = FakeApi()
        run(api)
        self.assertTrue(any(m == "PUT" and "/pins/" in p for m, p in api.calls))

    def test_rules_has_five(self):
        self.assertEqual(sum(1 for i in range(1, 6) if f"\n{i}. " in ds.RULES), 5)


if __name__ == "__main__":
    unittest.main()
