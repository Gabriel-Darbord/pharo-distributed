# Tests and checks

The tests need nothing but the image. The checks compare the library with other
programs, and measure it. They need more time, and some need Docker or
[uv](https://docs.astral.sh/uv/).

## Tests

Load the group `tests`, then run the packages `Distributed-Tests` and
`Distributed-Hadoop-Tests` in the test runner. They use at most four workers at
once. CI runs them on Linux for each version that the README names, and on Windows
and macOS for one of them.

The group `interleavings` adds the package `Distributed-Interleavings-Tests`, and loads
[pharo-interleavings](https://github.com/Gabriel-Darbord/pharo-interleavings) from GitHub.
These tests simulate two to six processes, and try the orders in which they can run. In
some of them a process is stopped, at each of its steps. They look at the end of a
future and at the actions that wait for it, at kept results, at the queue, and at the end
of a pool. Each test searches for some seconds. `DsInterleavingsTest seconds: 60` lets
each of them search for a minute.

In most tests the processes have the same priority. One test has waiters, actions, a
success and a cancellation at different priorities, so that one of them can interrupt
another that holds the lock of the future. This searches longer in it, for two minutes at
most and with up to 40,000 orders instead of 10,000:

```smalltalk
DsInterleavingsTest new longCompletionSearch
```

The answer says how many orders it tried. On a laptop, the test tried 2,400 to 3,300
orders in its ten seconds, and the longer search 28,000 to 38,000.

Three of the tests search in a class with a fault: a future that can lose an action, a
future that ends without its lock, and a queue that can lose an object. Each search must
find the fault, and the order that it found must fail again in the same way. For the future
without its lock, real processes must then fail in that way too.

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

On Windows, add `--python 3.11` after `uv run`, for each script that uses Spark: PySpark 4.0
loses its processes there with a newer Python. It is also much slower than on the other
systems. The file can come from another computer.

```smalltalk
DsPool workers: 4 do: [ :pool | (DsSparkChains on: '/tmp/chains.jsonl' in: pool) report ]
```

The same chains must give the same answers when some of their collections are kept,
saved, or cut in other partitions, at random, with little memory:

```smalltalk
pool := DsPool new workerCount: 4; keptMemory: 20000; start; yourself.
(DsKeptChains on: '/tmp/chains.jsonl' in: pool) seed: 7; report.
pool stop
```

**Programs in rounds, against Spark.** The script fetches two public data sets, a graph
with 1.2 million links and 581 012 measured pieces of forest. Then Spark computes a page
rank, a k-means and a logistic regression with them, 20 rounds each. The script says
where the data come from and checks that they are the expected ones:

```sh
uv run checks/spark_rounds.py /tmp/rounds
```

```smalltalk
(DsRoundsReport on: '/tmp/rounds') report
```

The page rank counts with whole numbers, so its answer must be equal to the last digit.
For the two others, each number may differ from that of Spark by one part in a thousand
million, because a sum of floats depends on the order of its parts. The report also has
the times with and without kept data.

## Workers that die

```smalltalk
DsKillCheck new killWorkers: 50.
DsKillCheck new killImages: 5
```

The first one kills a worker at a random moment of a job, again and again. The
second one kills the image that runs the job, while its workers write and read files.
Both look at the processes and at the files that are left, and the first one also at
the results. They run on Windows too.

```smalltalk
(DsRoundsKillCheck on: '/tmp/rounds') killInRuns: 100
```

This one kills workers during the page rank above, a hundred times over, with too little
memory for what it keeps. It takes about an hour. Each run has a number, which decides
when a worker dies and which one, so that a run can be done again.

## Processes that are stopped

```smalltalk
DsStopCheck new run: 30
```

It answers a text. In each round, 16 processes use one pool at the same time, whose
workers join with TLS. They send tasks, exchange, sort, keep results and write files. Most
of them get a time limit that is too short, or are terminated, at a random moment. Each
answer that comes must be that of a plain loop. At the end of a round the pool must still
give every answer, and all files of jobs and collections that nobody has any more must go.
Then the end of the pool is stopped too. At last the check counts the processes that
wait for ever, the workers and the directories that are left. A round takes about ten
seconds. The test `DsStopCheckTest` does two of them, so CI does it too.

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
