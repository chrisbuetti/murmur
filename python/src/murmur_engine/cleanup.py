"""Text cleanup pipeline: turns raw dictation into polished text.

Mirrors the Swift cleanup logic so both engines behave consistently. The pipeline
is a list of steps; each step is a pure function taking and returning a string.
This makes it trivial to unit test and to extend.
"""

from __future__ import annotations

import re
from collections.abc import Callable
from dataclasses import dataclass, field

CleanupStep = Callable[[str], str]

_FILLERS = ("um", "uh", "erm", "uhh", "umm", "hmm")
_FILLER_RE = re.compile(r"\b(" + "|".join(_FILLERS) + r")\b[,]?", re.IGNORECASE)
_DOUBLED_RE = re.compile(r"\b(\w+)(\s+\1\b)+", re.IGNORECASE)
_MULTISPACE_RE = re.compile(r"\s+")
_SPACE_BEFORE_PUNCT_RE = re.compile(r"\s+([.,!?;:])")


def strip_fillers(text: str) -> str:
    """Remove standalone filler words such as um and uh."""
    return _FILLER_RE.sub("", text)


def collapse_doubles(text: str) -> str:
    """Collapse immediately repeated words ('the the' -> 'the')."""
    return _DOUBLED_RE.sub(r"\1", text)


def normalize_whitespace(text: str) -> str:
    """Collapse runs of whitespace and remove spaces before punctuation."""
    text = _MULTISPACE_RE.sub(" ", text)
    text = _SPACE_BEFORE_PUNCT_RE.sub(r"\1", text)
    return text.strip()


def capitalize_first(text: str) -> str:
    """Capitalize the first alphabetic character."""
    return text[:1].upper() + text[1:] if text else text


@dataclass(slots=True)
class CleanupPipeline:
    """An ordered set of cleanup steps applied left to right.

    Args:
        steps: the cleanup functions to run. Defaults to the standard rules pass.
    """

    steps: list[CleanupStep] = field(
        default_factory=lambda: [
            strip_fillers,
            collapse_doubles,
            normalize_whitespace,
            capitalize_first,
        ]
    )

    def run(self, text: str) -> str:
        """Apply every step in order and return the cleaned text."""
        for step in self.steps:
            text = step(text)
        return text

    @classmethod
    def rules(cls) -> CleanupPipeline:
        """The default offline rules pipeline."""
        return cls()
