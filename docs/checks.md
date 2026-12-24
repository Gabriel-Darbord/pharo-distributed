# Tests and checks

The tests need nothing but the image. The checks compare the library with other
programs, and measure it. They need more time, and some need Docker or
[uv](https://docs.astral.sh/uv/).

## Tests

Load the group `tests`, then run the packages `Distributed-Tests` and
`Distributed-Hadoop-Tests` in the test runner. They use at most four workers at
once. CI runs them on Linux for each version that the README names.

## The answers of another engine

**TPC-H, against DuckDB.** The script writes the tables of this benchmark and the
answers of DuckDB to its 22 queries. `DsTpch` computes the same queries with
collections, and compares:

```sh
uv run checks/tpch.py /tmp/tpch 0.1
```

```smalltalk
DsPool workers: 4 do: [ :pool | (DsTpch on: '/tmp/tpch' in: pool) report ]
```

**Random operations, against Spark.** The script makes random data and random
chains of operations, runs them with PySpark, and writes what came out. It needs
Java 17 or later:

```sh
uv run checks/spark_chains.py /tmp/chains.jsonl 500
```

```smalltalk
DsPool workers: 4 do: [ :pool | (DsSparkChains on: '/tmp/chains.jsonl' in: pool) report ]
```

## Workers that die

```smalltalk
DsKillCheck new killWorkers: 50.
DsKillCheck new killImages: 5
```

The first one kills a worker at a random moment of a job, again and again. The
second one kills the image that runs the job. Both look at the results, at the
processes and at the files that are left.

## Speed and memory

[Measurements](measurements.md) says how to run them and what came out.

## Two machines

```sh
checks/machines/run.sh
```

It needs only Docker. Two containers on one network are the two machines: the
tests of `Distributed-Tests` run in one, with a worker in the other. A third
container has a worker with a wrong secret, which must be refused.

## The network between two machines

```sh
checks/machines/wire.sh
```

It needs only Docker. It captures all that goes between two containers during a
job, and searches it for words of the data, of the code, and for the secret. The
same job without protection shows that the search finds them.

Then it attacks. `openssl s_client` tries old protocols, another cipher, and no
certificate. A program between the pool and the worker changes a byte, repeats a
record or leaves one out. Each time the connection must end with an error that
says why, and the task that waits must not run.

## Hadoop

```sh
checks/hadoop/run.sh
```

It needs only Docker. It starts a real Hadoop and runs the tests of
`Distributed-Hadoop-Tests` with it. Pharo and `hdfs dfs` each read a file that the
other one wrote. Then Hadoop Streaming counts the words of a text with
`DsWordCount` and with a program in Python, and the counts must be the same.

These scripts take the version of Pharo from the variable `PHARO`: 130, 140 or
150.
