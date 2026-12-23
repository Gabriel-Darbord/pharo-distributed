"""Write lines of words, always the same for the same seed.

    python3 words.py 20261223 200000

A few words are frequent and most are rare, as in a language. Some are not ASCII.
"""

import random
import sys

seed, count = int(sys.argv[1]), int(sys.argv[2])
choice = random.Random(seed)
letters = "abcdefghijklmnopqrstuvwxyz" + "éàüßñøλж中文😀" + "0123456789-_.,;'\"%&\\"
words = ["".join(choice.choices(letters, k=choice.randint(1, 9))) for _ in range(20000)]
weights = [1 / (rank + 1) for rank in range(len(words))]

out = open(sys.stdout.fileno(), "w", encoding="utf-8", newline="\n")
for _ in range(count):
    out.write(" ".join(choice.choices(words, weights, k=choice.randint(0, 12))) + "\n")
