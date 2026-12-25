# /// script
# requires-python = ">=3.10,<3.13"
# dependencies = ["pyspark==4.0.1", "numpy==2.2.6", "psutil==7.0.0"]
# ///
"""Fetch two public data sets, and write what Spark answers to three programs that go over them in rounds.

    uv run checks/spark_rounds.py <directory> [rounds] [rows]

The data, which stay on this computer:

- The products that people bought together at Amazon on 2 March 2003, from the Stanford Large
  Network Dataset Collection (https://snap.stanford.edu/data/amazon0302.html):
  262 111 pages and 1 234 877 links. J. Leskovec, L. Adamic and B. Adamic, "The Dynamics of
  Viral Marketing", 2007.
- Covertype, from the UCI Machine Learning Repository (https://doi.org/10.24432/C50K5N):
  581 012 pieces of forest, of which the 10 columns with measurements are used. J. Blackard,
  1998. Creative Commons Attribution 4.0.

The programs:

- a page rank, in whole numbers: a rank of 1 is 10**12. So the sum of the parts does not depend on
  their order, and two right answers are equal to the last digit;
- k-means with 8 centers, by MLlib, from 8 pieces of forest at the same distance in the file;
- a logistic regression by MLlib, by descent along the whole gradient, that tells the most frequent
  kind of forest from the others.

DsRounds runs the same programs and compares. With rows, only so many rows of each data set are
used, for a quick try. Needs Java 17 or later.
"""
import gzip
import hashlib
import io
import json
import os
import pathlib
import sys
import time
import urllib.request
import zipfile

import numpy
from pyspark import SparkConf, SparkContext
from pyspark.mllib.classification import LogisticRegressionWithSGD
from pyspark.mllib.clustering import KMeans, KMeansModel
from pyspark.mllib.regression import LabeledPoint

LINKS = (
    "https://snap.stanford.edu/data/amazon0302.txt.gz",
    "5f1071ac04203b1bc8fc4af5fb473818a180ff1b97e3d7bd716d789801d1f2a3",
)
POINTS = (
    "https://archive.ics.uci.edu/static/public/31/covertype.zip",
    "89a975c2457cd48e824238ae43c5a3cb762e42c4b4078d9b44a4514055105f6d",
)
UNIT = 10**12
MEASURES = 10
CENTERS = 8
STEP = 4.0

directory = pathlib.Path(sys.argv[1])
rounds = int(sys.argv[2]) if len(sys.argv) > 2 else 20
rows = int(sys.argv[3]) if len(sys.argv) > 3 else None
directory.mkdir(parents=True, exist_ok=True)


def fetch(source):
    """The bytes at the address, once they are the expected ones."""
    address, expected = source
    kept = directory / address.rsplit("/", 1)[1]
    if not kept.exists():
        with urllib.request.urlopen(address, timeout=300) as answer:
            kept.write_bytes(answer.read())
    data = kept.read_bytes()
    found = hashlib.sha256(data).hexdigest()
    if found != expected:
        sys.exit(f"{kept} is not the file this check was made with: its SHA-256 is {found}")
    return data


def timed(name, block):
    start = time.monotonic()
    answer = block()
    print(f"{name}: {time.monotonic() - start:.1f} s with Spark")
    return answer


links = [
    tuple(map(int, line.split()))
    for line in gzip.decompress(fetch(LINKS)).decode().splitlines()
    if not line.startswith("#")
][:rows]
(directory / "links.csv").write_text("".join(f"{a},{b}\n" for a, b in links))

table = gzip.decompress(zipfile.ZipFile(io.BytesIO(fetch(POINTS))).read("covtype.data.gz")).decode()
points = [
    [int(field) for field in fields[:MEASURES]] + [int(fields[-1] == "2")]
    for fields in (line.split(",") for line in table.splitlines()[:rows])
]
(directory / "points.csv").write_text("".join(",".join(map(str, point)) + "\n" for point in points))
print(len(links), "links,", len(points), "points,", rounds, "rounds")

# Spark would take the first python3 of the PATH for its workers, which may be another version.
os.environ.setdefault("PYSPARK_PYTHON", sys.executable)
context = SparkContext(
    conf=SparkConf()
    .setMaster("local[4]")
    .setAppName("rounds")
    .set("spark.ui.enabled", "false")
    .set("spark.driver.memory", "4g")
    .set("spark.driver.host", "127.0.0.1")
    .set("spark.driver.bindAddress", "127.0.0.1")
)
context.setLogLevel("ERROR")


def page_rank():
    """Each page gives its rank in equal parts to the pages it links to. A page without links gives nothing."""
    given = context.parallelize(links, 8)
    targets = given.groupByKey(8).mapValues(list)
    pages = given.flatMap(lambda link: link).distinct().map(lambda page: (page, None))
    linked = pages.leftOuterJoin(targets, 8).mapValues(lambda pair: pair[1] or []).cache()
    ranks = linked.mapValues(lambda _: UNIT)
    for _ in range(rounds):
        parts = linked.join(ranks, 8).flatMap(
            lambda pair: [(target, pair[1][1] // len(pair[1][0])) for target in pair[1][0]]
        )
        sums = parts.reduceByKey(lambda a, b: a + b, 8)
        ranks = linked.leftOuterJoin(sums, 8).mapValues(
            lambda pair: UNIT * 15 // 100 + (pair[1] or 0) * 85 // 100
        )
    return sorted(ranks.collect())


measures = numpy.array(points, dtype=float)
starts = [points[i * len(points) // CENTERS][:MEASURES] for i in range(CENTERS)]
scales = [max(1, max(abs(point[i]) for point in points)) for i in range(MEASURES)]


def k_means():
    cached = context.parallelize(measures[:, :MEASURES], 8).cache()
    cached.count()
    model = KMeans.train(
        cached, CENTERS, maxIterations=rounds, epsilon=0.0,
        initialModel=KMeansModel([numpy.array(start, dtype=float) for start in starts]),
    )
    return [[float(number) for number in center] for center in model.clusterCenters]


def logistic_regression():
    divided = measures[:, :MEASURES] / numpy.array(scales, dtype=float)
    labeled = [LabeledPoint(label, row) for label, row in zip(measures[:, MEASURES], divided)]
    cached = context.parallelize(labeled, 8).cache()
    cached.count()
    model = LogisticRegressionWithSGD.train(
        cached, iterations=rounds, step=STEP, miniBatchFraction=1.0, regParam=0.0, regType=None,
        intercept=True, convergenceTol=0.0,
    )
    return [float(weight) for weight in model.weights] + [float(model.intercept)]


ranks = timed("page rank", page_rank)
(directory / "ranks.csv").write_text("".join(f"{page},{rank}\n" for page, rank in ranks))
answers = {
    "spark": context.version,
    "rounds": rounds,
    "starts": starts,
    "centers": timed("k-means", k_means),
    "scales": scales,
    "step": STEP,
    "weights": timed("logistic regression", logistic_regression),
}
(directory / "answers.json").write_text(json.dumps(answers, indent=1))
print("Spark", context.version)
context.stop()
