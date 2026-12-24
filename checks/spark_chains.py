# /// script
# requires-python = ">=3.10,<3.13"
# dependencies = ["pyspark==4.0.1"]
# ///
"""Make random chains of operations on random pairs, and write what PySpark answers.

    uv run checks/spark_chains.py <file> [count] [seed]

Each line of the file is a JSON object: the data, the operations and the answer.
DsSparkChains runs the same operations and compares. Needs Java 17 or later.
"""
import json
import os
import random
import sys

from pyspark import SparkConf, SparkContext

path = sys.argv[1]
count = int(sys.argv[2]) if len(sys.argv) > 2 else 500
seed = int(sys.argv[3]) if len(sys.argv) > 3 else 1
print("seed", seed, "chains", count)
rng = random.Random(seed)

LARGEST = 20000
WORDS = ["", "a", "b", "ab", "Ab", "zebra", "key", "Key", "x" * 40, "0", "10", "9"]


def random_keys(kind, how_many):
    pool = {
        "integer": lambda: rng.choice([rng.randint(-5, 5), rng.randint(-(10**6), 10**6), rng.randint(2**60, 2**70)]),
        "string": lambda: rng.choice(WORDS) + rng.choice(["", str(rng.randint(0, 9))]),
        "pair": lambda: (rng.randint(0, 5), rng.choice(WORDS)),
    }[kind]
    keys = [pool() for _ in range(how_many)]
    return keys


def random_data(kind):
    """Pairs of a key and an integer: none, few or many, spread or nearly all on one key."""
    size = rng.choice([0, 1, 2, 5, 20, 100, 400])
    keys = random_keys(kind, rng.choice([1, 3, 10, 200]))
    heavy = rng.choice(keys)
    skew = rng.choice([0, 0, 0.8, 0.95])
    pairs = [(heavy if rng.random() < skew else rng.choice(keys), rng.randint(-100, 100)) for _ in range(size)]
    return {"pairs": pairs, "partitions": rng.choice([1, 2, 3, 8])}


def number(value):
    return 0 if value is None else value


# Each operation: what it does in Spark, on pairs, and whether the order of the elements survives.
OPERATIONS = {
    "addToValue": (lambda r, o, a: r.map(lambda p: (p[0], p[1] + a)), True),
    "valueToKey": (lambda r, o, a: r.map(lambda p: (p[1] % (a + 1), p[1])), True),
    "swapSign": (lambda r, o, a: r.mapValues(lambda v: -v), True),
    "selectModulo": (lambda r, o, a: r.filter(lambda p: p[1] % (a + 1) == 0), True),
    "rejectAll": (lambda r, o, a: r.filter(lambda p: False), True),
    "repeat": (lambda r, o, a: r.flatMap(lambda p: [p] * (p[1] % 3)), True),
    "partitionPassed": (lambda r, o, a: r.mapPartitions(lambda ps: [p for p in ps if p[1] > a]), True),
    "sumByKey": (lambda r, o, a: r.reduceByKey(lambda x, y: x + y), False),
    "maxByKey": (lambda r, o, a: r.reduceByKey(max), False),
    "countByKey": (lambda r, o, a: r.aggregateByKey(0, lambda n, _: n + 1, lambda m, n: m + n), False),
    "groupByKey": (lambda r, o, a: r.groupByKey().map(lambda p: (p[0], sum(p[1]) * 1000 + len(p[1]))), False),
    "groupBySign": (lambda r, o, a: r.groupBy(lambda p: p[1] > 0).map(lambda g: (int(g[0]), sum(p[1] for p in g[1]))), False),
    "distinct": (lambda r, o, a: r.distinct(), False),
    "union": (lambda r, o, a: r.union(o), False),
    "unionItself": (lambda r, o, a: r.union(r), False),
    "join": (lambda r, o, a: r.join(o).map(lambda p: (p[0], p[1][0] * 7 + p[1][1])), False),
    "joinItself": (lambda r, o, a: r.join(r).map(lambda p: (p[0], p[1][0] * 7 + p[1][1])), False),
    "leftJoin": (lambda r, o, a: r.leftOuterJoin(o).map(lambda p: (p[0], p[1][0] * 7 + number(p[1][1]))), False),
    "rightJoin": (lambda r, o, a: r.rightOuterJoin(o).map(lambda p: (p[0], number(p[1][0]) * 7 + p[1][1])), False),
    "fullJoin": (lambda r, o, a: r.fullOuterJoin(o).map(lambda p: (p[0], number(p[1][0]) * 7 + number(p[1][1]))), False),
    "cogroup": (lambda r, o, a: r.cogroup(o).map(lambda p: (p[0], sum(p[1][0]) * 7 + sum(p[1][1]) + len(p[1][1]))), False),
    "sort": (lambda r, o, a: r.sortBy(lambda p: p), "sorted"),
    "sortDescending": (lambda r, o, a: r.sortBy(lambda p: p, ascending=False), "sorted"),
}
# These make the keys of the other data another type than ours.
CHANGES_KEYS = {"valueToKey", "groupBySign"}
NEEDS_OTHER = {"union", "join", "leftJoin", "rightJoin", "fullJoin", "cogroup"}

ACTIONS = {
    "collect": lambda r, a: r.collect(),
    "count": lambda r, a: r.count(),
    "sumOfValues": lambda r, a: r.values().sum(),
    "reduce": lambda r, a: r.values().fold(-(10**30), max),
    "aggregate": lambda r, a: list(r.values().aggregate((0, 0), lambda s, v: (s[0] + v, s[1] + 1), lambda s, t: (s[0] + t[0], s[1] + t[1]))),
    "take": lambda r, a: r.take(a),
    "isEmpty": lambda r, a: r.isEmpty(),
}


def random_chain(context):
    kind = rng.choice(["integer", "string", "pair"])
    data, other = random_data(kind), random_data(kind)
    rdd = context.parallelize(data["pairs"], data["partitions"])
    other_rdd = context.parallelize(other["pairs"], other["partitions"])
    is_ordered, same_keys, operations = True, True, []
    size = len(data["pairs"])
    for _ in range(rng.randint(1, 6)):
        name = rng.choice(list(OPERATIONS))
        if name in NEEDS_OTHER and not same_keys:
            continue
        argument = rng.randint(0, 9)
        run, keeps_order = OPERATIONS[name]
        result = run(rdd, other_rdd, argument)
        if "oin" in name or name == "unionItself":
            size = result.count()
            if size > LARGEST:
                continue
        rdd = result
        same_keys = same_keys and name not in CHANGES_KEYS
        is_ordered = keeps_order == "sorted" or (is_ordered and keeps_order)
        operations.append([name, argument])
    actions = [name for name in ACTIONS if name != "take" or is_ordered]
    action, argument = rng.choice(["collect", rng.choice(actions)]), rng.randint(0, 20)
    return {
        "data": data,
        "other": other,
        "operations": operations,
        "action": [action, argument],
        "isOrdered": is_ordered,
        "answer": ACTIONS[action](rdd, argument),
    }


# Spark would take the first python3 of the PATH for its workers, which may be another version.
os.environ.setdefault("PYSPARK_PYTHON", sys.executable)
context = SparkContext(conf=SparkConf().setMaster("local[4]").set("spark.ui.enabled", "false").set("spark.default.parallelism", "4"))
context.setLogLevel("ERROR")
used = {}
with open(path, "w") as file:
    for index in range(count):
        chain = random_chain(context)
        for name, _ in chain["operations"]:
            used[name] = used.get(name, 0) + 1
        file.write(json.dumps(chain) + "\n")
print("PySpark", context.version, "operations used:", dict(sorted(used.items())))
context.stop()
