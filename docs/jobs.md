# Seeing a job

Each result of a collection is a job. `pool jobs` has the last ones, the newest
at the end.

## As text

```smalltalk
pool jobs last report
```

```
Job 1, done, 0.33 s

stage  state  tasks    time  rows in  rows out     read  written  spilled  slowest task
    1   done  12/12  0.31 s  5000000        50        -  1.23 kB        -  0.08 s, middle 0.05 s, worker-1: 4583334 to: 5000000
    2   done  12/12  0.01 s        6         6  1.23 kB        -        -  0.00 s, middle 0.00 s, worker-1: 12 parts, 13 records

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

- **read** and **written** are the bytes in the files between the stages.
- **spilled** is what a task wrote because its memory was short.
- **slowest task** says how long it took, on which worker and for which piece.
  The middle is the median of all the tasks of the stage.

When the slowest task takes much longer than the middle one, one piece has much
more work than the others: perhaps one key has most of the values, or one file is
much larger. More partitions help with the second, not with the first.

## In the inspector

Inspect a pool to see its jobs and its workers. Inspect a job to see its stages,
its tasks and its report. A click on the title of a column sorts the table. The
tables change while the job runs.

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
