# Seeing a job

Each result of a collection is a job. `pool jobs` has the last ones, the newest
at the end.

## As text

```smalltalk
pool jobs last report
```

```
Job 1, done, 0.25 s

stage  state  tasks  from kept    time  rows in  rows out     read  written  spilled  skew  slowest task
    1   done  12/12          -  0.23 s  5000000        50        -  1.23 kB        -   1.0  0.06 s, middle 0.04 s, worker-3: 4166667 to: 4583333
    2   done  12/12          -  0.01 s        6         6  1.23 kB        -        -   2.0  0.00 s, middle 0.00 s, worker-1: 12 parts, 13 records

Stage 1, 12 tasks
	Interval of 5000000 elements
	select: [ :each | each isPrime ]
	collect: [ :prime | prime \\ 10 -> 1 ]
	combine, write by hash of the key in 12 partitions

Stage 2, 12 tasks, after stage 1
	reduceByKey: [ :a :b | a + b ]
	send the elements
```

A stage is a set of tasks that do the same on different pieces, and need nothing
from each other. A new stage begins where data changes worker.

- **from kept** counts the tasks that began with a [kept](keeping.md) partition.
- **read** and **written** are the bytes in the files between the stages.
- **spilled** is what a task wrote because its memory was short.
- **skew** is how many times more rows the largest task read than the middle one.
  With 1.0 the work is well spread.
- **slowest task** says how long it took, on which worker and for which piece.
  The middle is the median of all the tasks of the stage.

### A partition that is too large

When one task has much more to read than the others, a line under the table says
so:

```
Stage 2 is skewed: task 2-1 read 82000 rows, the one in the middle 2000.
```

Perhaps one key has most of the values, or one file is much larger. More partitions
help with the second, not with the first. For the first, take that key out and treat
it on its own, or use `reduceByKey:`, which combines the values before they move.

## What is kept

```smalltalk
pool keptReport
```

```
partitions  records  in memory  on disk  uses  skew  collection
    8 of 8   100000  447.52 kB        -     8  37.9  Kept: by key
```

Each line is a collection that keeps its partitions. **uses** counts the tasks that
began from one of them. When it stays at 0, it was not worth it to keep the
collection. More about one of them:

```smalltalk
sales kept report
```

```
Kept: by key
8 of 8 partitions, 100000 records. In memory: 447.52 kB. On disk: -. Used by 8 tasks.
Skewed: the largest partition has 360.80 kB, the one in the middle 9.53 kB.

partition  records       size  uses                        place
        1    82000  360.80 kB     1  ####################  worker-1
        3     4000   19.53 kB     1  #                     worker-3
        6     4000   19.53 kB     1  #                     worker-4
        4     3000   14.53 kB     1  #                     worker-4
```

The table has the largest partitions. `place` is a worker for a partition in
memory, and the disk for one in a file.

## In the inspector

Inspect a pool to see its jobs and its workers. Inspect a job to see its stages,
its tasks and its report. A click on the title of a column sorts the table. The
tables change while the job runs.

The tab "Kept" of a pool has the collections that keep their partitions. Inspect one
of them to see where each partition is.

Inspect a collection to see its plan.

## In code

```smalltalk
job := pool jobs last.
job state.
job progress.
job seconds.
job stages first slowestTask.
job stages first counters
```

`progress` is a number between 0 and 1. In a Playground, a progress bar shows it
while the job runs.

A finished job keeps its times and its sizes, and forgets the data.
