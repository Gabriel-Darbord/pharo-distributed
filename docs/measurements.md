# Measurements

This page says when a pool is faster than a plain loop, what a worker costs,
and what it costs to send objects. The design of the library follows from
these figures. They come from a laptop with an Apple M5 Max processor, with
Pharo 14, while other programs were running.

## Against a plain loop

The plain loop does the same work in one image, without the library. To
measure again, load the group `benchmarks` and evaluate:

```smalltalk
DsSpeed new report
```

Each time is the median of five runs, in milliseconds. In parentheses: how many
times faster than the plain loop. Below 1, the pool is slower.

| Work | plain loop, ms | 1 worker | 2 workers | 4 workers |
| --- | ---: | ---: | ---: | ---: |
| Compute: count the odd primes below 12000000 | 2680 | 2778 (0.96 times) | 1527 (1.75 times) | 784 (3.42 times) |
| Exchange: sum 4000000 numbers by 1000000 keys, and keep the largest sum | 1012 | 1188 (0.85 times) | 666 (1.52 times) | 320 (3.16 times) |
| Large answer: add 1 to 1000000 numbers, and bring all of them back | 3.9 | 230 (0.02 times) | 174 (0.02 times) | 130 (0.03 times) |
| Small work: sum the squares of 10000 numbers | 0.1 | 2.4 (0.03 times) | 2.5 (0.02 times) | 3.6 (0.02 times) |

Before the exchange was made faster, the same report on the same day gave 2481,
1811 and 969 ms for the second line, with one, two and four workers. The plain loop
of that line is the least steady figure here: it took 764 ms in that report, and
1012 in this one, for the same code.

- **Much computing for each element:** the pool is faster, nearly by the number
  of workers.
- **Much data that changes worker:** each record is written to a file and read
  again, which a plain loop does not do. One worker is slower than the plain
  loop. Two are a little faster, and four about three times as fast. A pool is
  also useful there when the data does not fit in the memory of one image.
- **Little work, or a large answer:** the pool is much slower. Use a plain
  loop.

## Keeping a result

The programs of [Checks](checks.md) that go in rounds, with their input kept in
the memory of the workers, and with their input computed again in each round.
Times in milliseconds, medians of three runs. The first five lines work on public
data: a graph of 1.2 million links, and 581012 points of 10 numbers. To measure
again, load the group `checks`, write the data with `checks/spark_rounds.py`, and
evaluate:

```smalltalk
(DsRoundsReport on: 'the directory of the data') report
```

| Program | 1 worker: computed again | kept | 2 workers: computed again | kept | 4 workers: computed again | kept |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Page rank, 20 rounds | 34561 | 17997 | 19293 | 10786 | 10095 | 5954 |
| Page rank, 20 rounds, each one a job | 64367 | 18637 | 37576 | 11371 | 19175 | 6217 |
| k-means, 20 rounds | 24368 | 13161 | 12316 | 6792 | 6432 | 3457 |
| Logistic regression, 20 rounds | 18283 | 6137 | 9378 | 3318 | 4921 | 1643 |
| Logistic regression, 1 round | 918 | 1147 | 469 | 635 | 261 | 327 |
| Sum of 4000000 numbers, 20 rounds | 1190 | 1305 | 687 | 739 | 383 | 399 |

The answers are those of Spark each time: page rank to the last digit, and the
others with a relative difference of at most 2.1e-12.

- **Page rank** gains less than half, because the exchange of each round has to be
  done in both cases. When each round is a job of its own, the input is read again
  by each job, and the gain is three times.
- **One round** of the logistic regression reads its data once. To keep them is
  then a loss of a quarter to a third.
- **The sum** adds 1 to numbers that are made on the spot. To make them again is
  quicker than to read them back.

## A history that grows

A program with 1000 keys makes its next data from the last ones, with an exchange
in each round, and asks for the size in each round. Two workers. Times of single
rounds, in milliseconds:

| Round | 1 | 10 | 20 | 40 | 80 | 120 | 200 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| nothing kept | 37 | 153 | 291 | 548 | | | |
| `keep` in each round | 35 | 27 | 27 | 25 | 24 | 25 | 24 |

Without a cut, 40 rounds took 11.9 s. With `keep`, 200 rounds took 5.1 s. With
`saved` in every tenth round, 120 rounds took 2.6 s, and the history stays short.

A long chain without an exchange costs little: 100, 1000 and 5000 `collect:` after
each other took 22, 65 and 313 ms.

## The cost of encryption

`DsEncryptionCost new report`, in the group `benchmarks`. Four workers run on this
computer. "One machine" is a usual pool, whose workers read the files of each
other. In the two other columns the pool treats its workers as if they were on other
machines, so all data goes through sockets, without and with encryption.

| 4 workers, ms | written for other workers | one machine | several, not encrypted | several, encrypted |
| --- | ---: | ---: | ---: | ---: |
| Exchange of numbers: sum 4000000 numbers by 1000000 keys | 30 MB | 329 | 522 | 528 |
| Exchange of texts: sort 1000000 texts of 100 characters | 96 MB | 458 | 490 | 485 |
| Small tasks: 1000 tasks, one after the other | 0 MB | 253 | 248 | 267 |

The cost of encryption is within the noise for the work with much data, and about
7 percent for a thousand tiny tasks. What costs is that the data goes through
sockets at all. No network is between these workers. A slow one hides the cost even
more. On a very fast one, the processor may become the limit.

## The way of one block

The exchange of the first table, seen from one task with 500 000 records, before and
after it was made faster. In milliseconds:

| Step | before | after |
| --- | ---: | ---: |
| Combine the records with the same key | 156 | 53 |
| Write the chunks | 65 | 21 |
| Both together, as a task does it | 264 | 113 |
| Read the chunks | 29 | 8 |
| Merge them in the reader | 153 | 48 |

- **Combining** used a `Dictionary`, which looks for each key twice: once to find
  it, once to store it. `DsKeyTable` looks once.
- **Numbers** are written and read by messages that the virtual machine compiles in
  place.
- **Combining that does not pay is left out.** When more than nine of ten keys were
  new in the first records of a task, the next ones are sent as they are. Later the
  task looks again.
- **Not done:** about a third of the time of combining is garbage collection, from
  tables that grow. A larger heap for the workers gained 3 to 7 percent, and took
  more memory.

Whole jobs with two workers, one or two million records, in milliseconds:

| Job | before | after |
| --- | ---: | ---: |
| Sum by 1000000 keys | 950 | 426 |
| Sum by 200000 keys | 512 | 398 |
| Sum by 1000 keys | 152 | 92 |
| Sum by 200000 keys that are texts | 838 | 438 |
| Mean by 100000 keys | 405 | 314 |
| `groupByKey`, 100000 keys | 225 | 186 |
| `join:` with 200000 pairs | 353 | 263 |
| `distinct`, 300000 different numbers | 432 | 221 |
| `sorted` | 244 | 246 |

## More data than memory

`DsMemoryCheck new report`, in the group `checks`, sorts and groups 16 million
pairs of a number and a text of 100 characters. Two workers of 256 MB each do
it.

```
Sort: 1602 MB exchanged, 3.1 times the memory of all workers, in 18 s, 0 MB written because the memory was short
Group by key: 1602 MB exchanged, 3.1 times the memory of all workers, in 58 s, 1665 MB written because the memory was short
worker-1 took at most 192 MB of 256
worker-2 took at most 192 MB of 256
0 workers lost
The results are right
```

A sort writes sorted runs in any case, so it has nothing more to write when the
memory is short. The memory of a worker is what the operating system counts.

## On Windows

The same measures on two machines that GitHub rents for its workflows, one with Linux
and one with Windows Server. Both have four virtual processors, and Pharo 14. The first
line does not use the library: it says how much slower Pharo itself is on the second
machine. Medians, in milliseconds:

| Work | Linux | Windows | times slower |
| --- | ---: | ---: | ---: |
| Plain loop: fill a `Dictionary` 2000000 times | 535 | 762 | 1.4 |
| Start 4 workers, and stop them | 221 | 312 | 1.4 |
| 1000 tasks that do nothing, one after the other | 398 | 1167 | 2.9 |
| Exchange of numbers: sum 4000000 numbers by 1000000 keys, 4 workers | 1022 | 1195 | 1.2 |
| Exchange of texts: sort 1000000 texts of 100 characters, 4 workers | 1678 | 2156 | 1.3 |
| Sort 1 GB with 2 workers of 256 MB | 19243 | 27892 | 1.4 |

Only the small tasks are slower than the machine explains. A task that does nothing
takes 1.2 ms there, and 0.4 ms on Linux. The time goes in the virtual machine: each time
that an image waits for a socket on Windows, it starts a thread for this, and ends it
afterwards. A round trip between two sockets of one image, without the library, took
0.45 ms on a computer where a program in Python needed 0.04 ms. The library cannot
change it, and a task of a tenth of a second does not notice it.

## What a worker and sending cost

To measure again:

```smalltalk
DsMeasure new report
```

It takes about a minute and answers the text below. Each time is the median of
three to seven runs. "Socket" and "file" are two trips: to a worker and back,
or a write and a read.

Pharo 14 on MacOSX, image of 130 MB in memory

| Start of a worker |  |
| --- | ---: |
| write the copy of the image | 53.4 ms |
| size of the copy | 76 MB |
| start a worker until it is connected | 50.2 ms |
| memory of a worker that has done nothing | 96 MB |

| Objects | count | bytes with Fuel | Fuel writes, ms | Fuel reads, ms | by columns writes, ms | by columns reads, ms | socket, ms | file, ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| integers | 100 | 660 | 0.3 | 0.0 | 0.0 | 0.0 | 0.1 | 0.2 |
| integers | 1000 | 5204 | 0.8 | 0.1 | 0.0 | 0.0 | 0.1 | 0.2 |
| integers | 10000 | 49640 | 6.7 | 0.4 | 0.1 | 0.0 | 0.1 | 0.2 |
| integers | 100000 | 593730 | 71.2 | 4.5 | 1.4 | 0.3 | 0.4 | 0.3 |
| integers | 1000000 | 5934517 | 981.2 | 87.2 | 13.0 | 3.3 | 5.1 | 1.3 |
| strings of 10 characters | 100 | 1435 | 0.5 | 0.0 | 0.0 | 0.0 | 0.1 | 0.2 |
| strings of 10 characters | 1000 | 13238 | 1.1 | 0.1 | 0.0 | 0.0 | 0.1 | 0.2 |
| strings of 10 characters | 10000 | 130238 | 7.3 | 0.6 | 0.5 | 0.2 | 0.2 | 0.2 |
| strings of 10 characters | 100000 | 1400241 | 94.8 | 6.7 | 4.7 | 1.8 | 0.9 | 0.4 |
| strings of 10 characters | 1000000 | 14000241 | 1999.5 | 148.5 | 175.4 | 24.6 | 103.9 | 47.7 |
| associations string -> integer | 100 | 2123 | 1.3 | 0.0 | 0.0 | 0.0 | 0.2 | 0.2 |
| associations string -> integer | 1000 | 19104 | 3.1 | 0.2 | 0.1 | 0.0 | 0.1 | 0.2 |
| associations string -> integer | 10000 | 190104 | 33.9 | 2.0 | 1.0 | 0.3 | 0.2 | 0.2 |
| associations string -> integer | 100000 | 2234609 | 421.4 | 27.7 | 10.2 | 3.1 | 1.3 | 0.5 |
| associations string -> integer | 1000000 | 22934609 | 7232.8 | 503.3 | 242.7 | 121.2 | 97.2 | 51.9 |

## What was decided from it

- **A worker is a copy of the running image.** Writing the copy and starting a
  worker from it take about a tenth of a second together. The worker has the
  same code by construction, with the changes that are not saved yet. An image
  that loads the code from its repository would take many seconds, and could
  hold other code. The price: a worker also holds a copy of the objects of the
  image. When that is too much, `DsPool>>imageFile:` names another image to
  start from.
- **Records are written by columns, not with Fuel.** Turning objects into bytes
  is what costs: for a million pairs, Fuel needs seconds, and the socket a tenth
  of a second. So arrays of integers, floats, strings, dates, booleans, pairs
  and rows have a format of their own (`DsRecordWriter`), which is about 30
  times faster to write. Everything else goes through Fuel.
- **A kept partition is bytes, not objects.** It is written by columns, like the data
  of an exchange. So its size is known, it does not slow down the garbage collection
  of the worker, and it goes to a file or to another worker as it is. The price is
  to read it in each job.
- **Partitions exchange their data through files.** A file costs no more than a
  socket. It leaves the memory of the worker, and it is still there when the
  worker that wrote it is dead. Tasks and results go through sockets, because
  someone waits for them.
- **A task should last a tenth of a second or more.** Sending a small task and
  its result takes less than a millisecond, so the cost of a task is then below
  one percent. A few partitions for each worker are enough: more of them only
  add tasks.
- **Records travel in chunks** of some thousands. That is enough for the format
  by columns to pay, and small enough to hold one chunk of each partition in
  memory.
