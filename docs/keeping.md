# Keeping a result

Each job computes its collection from the beginning. When several jobs go over
the same collection, ask the workers to keep its partitions:

```smalltalk
pool := DsPool workers: 4.
points := ((pool csv: 'points.csv')
	collect: [ :row | row collect: [ :each | each asNumber ] ]) keep.

points size.                                   "reads the file, and keeps the points"
points count: [ :each | each first > 0 ].      "finds them in the memory of the workers"
points drop.
pool stop
```

`keep` computes nothing. It answers another collection: send the next messages to
that one. The first job that needs a partition keeps it, and the later jobs use
it. A task goes to the worker that has its data. When that worker stays busy, the
task goes to another one, which then gets the data from the first.

An answer never depends on whether something was kept.

## Three ways

| Message | Where the partitions are | When there is no room, or a worker is lost |
| --- | --- | --- |
| `keep` | in the memory of the workers | what has no room goes to a file. What is lost is computed again |
| `keepInMemory` | in the memory of the workers | computed again |
| `saved` | in files, written at once by a job of its own | what has no room does not matter. The files do not go with a worker |

- **`keep`** is right most of the time.
- **`keepInMemory`** is for data that are quicker to compute than to read from the
  disk. Do not use it for a result behind an exchange: to compute one partition
  again, the whole exchange has to run again.
- **`saved`** cuts a long history. See below.

## When it pays

It pays when the partitions cost more to compute than to read back, and when they
are read more than once.

- **Yes:** the lines of a file that were cut and converted, the result of a join,
  a `groupByKey` or a sort, and each input of a program that goes in rounds.
- **No:** a collection that one job uses. Writing the partitions down costs time,
  and nobody reads them.
- **No:** elements that are quick to compute, as the numbers of an interval plus
  one. A kept partition is bytes, which have to be turned into objects each time.

Times in milliseconds, from [Measurements](measurements.md). Page rank,
k-means and the logistic regression give the answers of Spark in each case.

| Program | 1 worker: computed again | kept | 2 workers: computed again | kept | 4 workers: computed again | kept |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Page rank, 20 rounds | 34561 | 17997 | 19293 | 10786 | 10095 | 5954 |
| Page rank, 20 rounds, each one a job | 64367 | 18637 | 37576 | 11371 | 19175 | 6217 |
| k-means, 20 rounds | 24368 | 13161 | 12316 | 6792 | 6432 | 3457 |
| Logistic regression, 20 rounds | 18283 | 6137 | 9378 | 3318 | 4921 | 1643 |
| Logistic regression, 1 round | 918 | 1147 | 469 | 635 | 261 | 327 |
| Sum of 4000000 numbers, 20 rounds | 1190 | 1305 | 687 | 739 | 383 | 399 |

The two last lines lose. In the first of them, one round reads the data, so that
nobody uses what was kept. In the other, adding 1 is quicker than reading a number.

## How much memory

`keptMemory:` says how many bytes each worker may keep, for all collections
together:

```smalltalk
pool := DsPool new
	workerCount: 4;
	memoryLimit: 2 * 1024 * 1024 * 1024;
	keptMemory: 1024 * 1024 * 1024;
	start;
	yourself
```

Without it, a worker keeps up to a third of the memory that the copy of your image
leaves. With 0, nothing stays in memory: `keep` then uses files only.

You can send `keptMemory:` to a pool that runs. The workers then put away at once
what is over the new limit.

When a partition needs room, the partitions of other collections make place for
it, first those that were not used for the longest time. A partition never pushes
out one of its own collection: in a collection that is too large, that would throw
out each partition just before it is needed.

`pool keptReport` and `points kept report` say what is kept, where, how large and
how often used. [Seeing a job](jobs.md) shows them.

## Programs that go in rounds

A program that makes its next data from the last ones has a history that grows
with each round. Nothing is computed at once, so the tenth round holds the nine
before it. When each round is a job, the tenth job computes all of them again.

Keep the data of each round, and drop those of the round before:

```smalltalk
data := start keep.
1 to: 200 do: [ :round |
	next := (step value: data) keep.
	next size.
	data drop.
	data := next ]
```

The step may read variables that the loop assigns. Each collection keeps the values
of its own round. When the step needs an object that changes, such as the centers of
a k-means, make a new object in each round.

A round then takes the same time at the end as at the beginning. The history is
still there, for the case that a worker is lost. With `keep`, a worker of the same
machine leaves its files when it ends, but not what it had in memory. To compute
that again, the job goes back through all the rounds whose data were dropped.

`saved` ends the history. It runs a job at once, and answers a collection that
only reads files:

```smalltalk
next := round \\ 10 = 0
	ifTrue: [ (step value: data) saved ]
	ifFalse: [ (step value: data) keep ]
```

The files are in the directory of the pool, on its machine. Workers of other
machines send their partitions there, and read them from there. When the files are
gone, the collection cannot be computed, and says so with an error.

## Until when

- `drop` forgets a collection. The workers free its memory and remove its files.
  The collection can still be computed, unless it was `saved`.
- When your image holds the collection no more, the same happens by itself after a
  garbage collection.
- At the end of the pool nothing stays.
- **When you change code, all that was kept is forgotten**, because the new code
  could give something else. It is computed again when it is needed.
- What was `saved` stays as it is when you change code. But the new code may put a
  key in another partition. So, after any change of code, an operation that needs the
  pairs of a key together moves the saved pairs again, in each job. Send `saved` to
  `partitionedByKey` of the collection to do it once.
- When a worker is lost, only what it had is computed again.

`first`, `first:` and `isEmpty` use what is kept, but they keep nothing. They stop at
the first elements, and compute none that nobody asked for.
