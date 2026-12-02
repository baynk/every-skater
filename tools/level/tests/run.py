"""Kit tests. Run:  blender -b --factory-startup -P tools/level/tests/run.py -- [filter]"""
import os
import sys
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
sys.path.insert(0, HERE)

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
loader = unittest.TestLoader()
if args:
    loader.testNamePatterns = ["*%s*" % a for a in args]
suite = loader.discover(HERE, pattern="test_*.py")
res = unittest.TextTestRunner(verbosity=2, stream=sys.stdout).run(suite)
print("KIT TESTS: %d run, %d failed" % (res.testsRun, len(res.failures) + len(res.errors)))
sys.stdout.flush()
os._exit(0 if res.wasSuccessful() else 1)
