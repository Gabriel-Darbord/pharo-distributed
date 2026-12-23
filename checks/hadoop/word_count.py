"""The word count of DsWordCount, in Python, for Hadoop Streaming.

    python3 word_count.py map
    python3 word_count.py reduce
"""

import itertools
import sys

lines = open(sys.stdin.fileno(), encoding="utf-8", newline="\n")
out = open(sys.stdout.fileno(), "w", encoding="utf-8", newline="\n")

if sys.argv[1] == "map":
    for line in lines:
        for word in line.rstrip("\n").split(" "):
            if word:
                out.write(f"{word}\t1\n")
else:
    pairs = (line.rstrip("\n").split("\t") for line in lines)
    for word, group in itertools.groupby(pairs, key=lambda pair: pair[0]):
        out.write(f"{word}\t{sum(int(count) for _, count in group)}\n")
