"""What an app is started with when somebody double-clicks it: Launch Services adds Info.plist's LSEnvironment; who runs the binary by hand has to add it."""
import os
import plistlib


def env_of(app, env=None):
    e = dict(os.environ if env is None else env)
    p = os.path.join(app, "Contents", "Info.plist")
    if os.path.exists(p):
        with open(p, "rb") as f:
            e.update({k: str(v) for k, v in plistlib.load(f).get("LSEnvironment", {}).items()})
    return e
