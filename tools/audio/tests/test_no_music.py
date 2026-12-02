"""Where nobody has music (tools/audio/no_music.py): what does not need the model."""
import sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import no_music as N


def test_a_stretch_is_free_of_music_only_if_every_window_in_it_is():
    t = np.arange(0.0, 30.0, 2.5)
    m = np.zeros(len(t))
    assert N.stretches(t, m, 35.0) == [(0.0, 10.0), (10.0, 20.0), (20.0, 30.0)]
    m[(t >= 12.0) & (t < 15.0)] = 0.6                  # (a song begins in the middle of the second one)
    # (a song begins inside the window that begins at 12.5: what reaches into it is no stretch)
    assert N.stretches(t, m, 35.0) == [(0.0, 10.0), (17.5, 27.5)]


def test_a_stretch_needs_the_whole_file_under_it():
    t = np.arange(0.0, 20.0, 2.5)
    assert N.stretches(t, np.zeros(len(t)), 19.0) == [(0.0, 10.0)]
    assert N.stretches(t, np.full(len(t), 0.5), 25.0) == []


def test_windows_that_are_quieter_than_a_murmur_are_no_stretch():
    t = np.arange(0.0, 10.0, 2.5)
    assert N.stretches(t, np.zeros(len(t)), 15.0, loud=np.full(len(t), -70.0)) == []
