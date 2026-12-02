#!/usr/bin/env python3
"""Work through segments: masks (SAM2), then 2D votes, then fusion. Finished stages are skipped, so it can be rerun.

  runq.py NAME [NAME ...]        one process, models loaded once
"""
import os
import sys
import time
import traceback
os.environ["PYTORCH_ENABLE_MPS_FALLBACK"] = "1"
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import torch
import segio
from segs import SEGS


def main(names):
    import sam
    from transformers import Sam2VideoModel, Sam2VideoProcessor
    proc = Sam2VideoProcessor.from_pretrained(sam.MODEL, local_files_only=True)
    model = Sam2VideoModel.from_pretrained(sam.MODEL, local_files_only=True, dtype=sam.DT).to("mps").eval()
    import pose2d
    import fuse
    import autoprompt
    for name in names:
        for attempt in range(3):
            try:
                if not os.path.exists(segio.d(name, "prompts.json")):
                    if not os.path.exists(segio.d(name, "det.json")):
                        print("no det", name, flush=True)
                        break
                    autoprompt.run(name)
                if not os.path.exists(segio.d(name, "masks.npz")):
                    sam.run(name, proc, model)
                if not os.path.exists(segio.d(name, "pose_raw.npz")):
                    pose2d.main([name])
                if not os.path.exists(segio.d(name, "fused.npz")):
                    fuse.run(name)
                break
            except Exception as e:
                print("FAILED", name, attempt, repr(e)[:300], flush=True)
                traceback.print_exc()
                torch.mps.empty_cache()
                time.sleep(20)


if __name__ == "__main__":
    main(sys.argv[1:])
