"""Local listening models (no network): AST AudioSet tagger and two CLAP encoders."""
import os
os.environ.setdefault("HF_HUB_OFFLINE", "1")
os.environ.setdefault("TRANSFORMERS_OFFLINE", "1")
os.environ.setdefault("TOKENIZERS_PARALLELISM", "false")
import warnings
warnings.filterwarnings("ignore")
from pathlib import Path
import numpy as np
import torch
import soxr
import transformers
transformers.logging.set_verbosity_error()

ROOT = Path(__file__).resolve().parents[2]
M = ROOT / "work/models"
DEV = os.environ.get("LISTEN_DEV") or ("mps" if torch.backends.mps.is_available() else "cpu")      # (LISTEN_DEV=cpu: a handful of sounds without a turn of the card)


class Tagger:
    """Audio Spectrogram Transformer, 527 AudioSet classes (has a 'Skateboard' class)."""

    def __init__(self, dev=DEV):
        from transformers import ASTFeatureExtractor, ASTForAudioClassification
        p = str(M / "ast-audioset")
        self.fe = ASTFeatureExtractor.from_pretrained(p)
        self.m = ASTForAudioClassification.from_pretrained(p).eval().to(dev)
        self.dev = dev
        self.labels = [self.m.config.id2label[i] for i in range(527)]
        self.ix = {l: i for i, l in enumerate(self.labels)}

    @torch.no_grad()
    def __call__(self, xs, sr=48000, bs=8):
        """xs: list of mono arrays (<=10.24 s each). Returns (probs [n,527], emb [n,768])."""
        P, E = [], []
        for i in range(0, len(xs), bs):
            b = [soxr.resample(np.asarray(x, dtype=np.float32), sr, 16000) if sr != 16000 else x for x in xs[i:i + bs]]
            # AST pads short input with zeros; tile very short clips so the class is not "silence"
            b = [np.tile(y, int(np.ceil(16000 * 1.0 / max(len(y), 1))))[: max(len(y), 16000)] if len(y) < 16000 else y for y in b]
            f = self.fe(b, sampling_rate=16000, return_tensors="pt")
            o = self.m(f["input_values"].to(self.dev), output_hidden_states=True)
            P.append(torch.sigmoid(o.logits).float().cpu().numpy())
            h = o.hidden_states[-1][:, :2].mean(1)
            E.append(h.float().cpu().numpy())
        return np.concatenate(P), np.concatenate(E)


class Clap:
    def __init__(self, name="clap-htsat-unfused", dev=DEV):
        from transformers import ClapModel, ClapProcessor
        p = str(M / name)
        self.m = ClapModel.from_pretrained(p, use_safetensors=False).eval().to(dev)
        self.p = ClapProcessor.from_pretrained(p)
        self.dev = dev
        self.scale = float(self.m.logit_scale_a.exp().item())

    @torch.no_grad()
    def audio(self, xs, sr=48000, bs=8):
        out = []
        for i in range(0, len(xs), bs):
            b = [np.asarray(x, dtype=np.float32) for x in xs[i:i + bs]]
            if sr != 48000:
                b = [soxr.resample(x, sr, 48000) for x in b]
            b = [x / max(np.max(np.abs(x)), 1e-5) * 0.7 for x in b]
            f = self.p.feature_extractor(b, sampling_rate=48000, return_tensors="pt")
            f = {k: v.to(self.dev) for k, v in f.items() if k in ("input_features", "is_longer")}
            e = self.m.get_audio_features(**f)
            e = getattr(e, "pooler_output", e)
            e = torch.nn.functional.normalize(e, dim=-1)
            out.append(e.float().cpu().numpy())
        return np.concatenate(out)

    @torch.no_grad()
    def text(self, ts):
        f = self.p.tokenizer(list(ts), padding=True, return_tensors="pt")
        f = {k: v.to(self.dev) for k, v in f.items() if k in ("input_ids", "attention_mask")}
        e = self.m.get_text_features(**f)
        e = getattr(e, "pooler_output", e)
        return torch.nn.functional.normalize(e, dim=-1).float().cpu().numpy()


def windows(x, sr=48000, win=5.0, hop=2.5, minlen=0.4):
    """Cut a long signal into windows; returns list of (start_s, array)."""
    n, h = int(win * sr), int(hop * sr)
    if len(x) <= n:
        return [(0.0, x)]
    out = [(i / sr, x[i:i + n]) for i in range(0, len(x) - n + 1, h)]
    last = len(x) - n
    if last / sr - out[-1][0] > hop * 0.3:
        out.append((last / sr, x[last:]))
    return out
