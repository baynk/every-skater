"""Run one of these scripts under python -I (isolated), for stages that open downloaded files: python -I tools/art/iso.py SCRIPT ARGS..."""
import os
import runpy
import sys

here = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, here)
script = os.path.join(here, sys.argv[1])
sys.argv = sys.argv[1:]
runpy.run_path(script, run_name="__main__")
