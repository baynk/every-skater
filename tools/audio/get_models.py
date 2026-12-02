#!/usr/bin/env python3
"""Download open (ungated) listening-model weights into work/models/.

Usage: .venv/bin/python -I tools/audio/get_models.py [clap] [ast] [larger] ...
"""
import os, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
os.environ["HF_HOME"] = str(ROOT / "work/models/hf")
os.environ["HF_HUB_DISABLE_TELEMETRY"] = "1"
from huggingface_hub import snapshot_download

COMMON = ["*.json", "*.txt", "*.model"]
SETS = {
    "clap": ("laion/clap-htsat-unfused", COMMON + ["pytorch_model.bin"], "clap-htsat-unfused"),
    "larger": ("laion/larger_clap_general", COMMON + ["pytorch_model.bin"], "larger_clap_general"),
    "ast": ("MIT/ast-finetuned-audioset-10-10-0.4593", COMMON + ["model.safetensors"], "ast-audioset"),
    "omni": ("ggml-org/Qwen2.5-Omni-7B-GGUF",
             ["Qwen2.5-Omni-7B-Q4_K_M.gguf", "mmproj-Qwen2.5-Omni-7B-Q8_0.gguf", "README.md"], "qwen2.5-omni-7b"),
    "gemma4e4b": ("ggml-org/gemma-4-E4B-it-GGUF",
                  ["gemma-4-E4B-it-Q4_0.gguf", "mmproj-gemma-4-E4B-it-Q8_0.gguf", "README.md"], "gemma-4-e4b"),
    "qwen2audio": ("mlx-community/Qwen2-Audio-7B-Instruct-4bit", COMMON + ["*.safetensors"], "qwen2-audio-7b-mlx4"),
}

for name in sys.argv[1:] or ["clap", "larger", "ast"]:
    repo, pats, local = SETS[name]
    p = snapshot_download(repo, allow_patterns=pats, local_dir=str(ROOT / "work/models" / local))
    print(name, "->", p, flush=True)
