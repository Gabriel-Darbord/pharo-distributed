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
| Compute: count the odd primes below 12000000 | 3060 | 3027 (1.01 times) | 1618 (1.89 times) | 832 (3.68 times) |
| Exchange: sum 4000000 numbers by 1000000 keys, and keep the largest sum | 1624 | 3382 (0.48 times) | 2386 (0.68 times) | 1187 (1.37 times) |
| Large answer: add 1 to 1000000 numbers, and bring all of them back | 4.9 | 373 (0.01 times) | 263 (0.02 times) | 199 (0.02 times) |
| Small work: sum the squares of 10000 numbers | 0.1 | 3.0 (0.02 times) | 3.8 (0.02 times) | 4.4 (0.02 times) |

An earlier report on the same laptop gave 3.29 times for the first line with
four workers, and 1.03 times for the second.

- **Much computing for each element:** the pool is faster, nearly by the number
  of workers.
- **Much data that changes worker:** each record is written to a file and read
  again, which a plain loop does not do. One or two workers are slower than the
  plain loop. Four are about as fast or a little faster. The pool is still
  useful there when the data does not fit in the memory of one image.
- **Little work, or a large answer:** the pool is much slower. Use a plain
  loop.

## More data than memory

`DsMemoryCheck new report`, in the group `checks`, sorts and groups 16 million
pairs of a number and a text of 100 characters. Two workers of 256 MB each do
it.

```
Sort: 1602 MB exchanged, 3.1 times the memory of all workers, in 20 s, 0 MB written because the memory was short
Group by key: 1602 MB exchanged, 3.1 times the memory of all workers, in 66 s, 1615 MB written because the memory was short
worker-1 took at most 198 MB of 256
worker-2 took at most 198 MB of 256
0 workers lost
The results are right
```

A sort writes sorted runs in any case, so it has nothing more to write when the
memory is short. The memory of a worker is what the operating system counts.

## What a worker and sending cost

To measure again:

```smalltalk
DsMeasure new report
```

It takes about a minute and answers the text below. Each time is the median of
three to seven runs. "Socket" and "file" are two trips: to a worker and back,
or a write and a read.

Pharo 14 on MacOSX, image of 137 MB in memory

| Start of a worker |  |
| --- | ---: |
| write the copy of the image | 59.8 ms |
| size of the copy | 68 MB |
| start a worker until it is connected | 59.4 ms |
| memory of a worker that has done nothing | 88 MB |

| Objects | count | bytes with Fuel | Fuel writes, ms | Fuel reads, ms | by columns writes, ms | by columns reads, ms | socket, ms | file, ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| integers | 100 | 660 | 0.6 | 0.0 | 0.0 | 0.0 | 0.1 | 0.5 |
| integers | 1000 | 5204 | 1.6 | 0.1 | 0.0 | 0.0 | 0.1 | 0.3 |
| integers | 10000 | 49640 | 8.8 | 0.5 | 0.5 | 0.3 | 0.1 | 0.6 |
| integers | 100000 | 593730 | 95.8 | 5.1 | 4.4 | 2.7 | 0.5 | 0.5 |
| integers | 1000000 | 5934517 | 1338.0 | 129.3 | 46.1 | 26.0 | 4.3 | 1.9 |
| strings of 10 characters | 100 | 1435 | 0.8 | 0.0 | 0.0 | 0.0 | 0.1 | 0.2 |
| strings of 10 characters | 1000 | 13238 | 2.0 | 0.1 | 0.1 | 0.0 | 0.2 | 0.5 |
| strings of 10 characters | 10000 | 130238 | 10.4 | 0.8 | 0.8 | 0.4 | 0.2 | 0.3 |
| strings of 10 characters | 100000 | 1400241 | 129.6 | 8.5 | 8.1 | 4.2 | 0.8 | 0.6 |
| strings of 10 characters | 1000000 | 14000241 | 2320.2 | 170.4 | 209.3 | 51.3 | 92.6 | 47.7 |
| associations string -> integer | 100 | 2123 | 1.2 | 0.1 | 0.0 | 0.0 | 0.2 | 0.3 |
| associations string -> integer | 1000 | 19104 | 4.2 | 0.2 | 0.2 | 0.1 | 0.1 | 0.4 |
| associations string -> integer | 10000 | 190104 | 42.4 | 2.3 | 1.7 | 0.8 | 0.2 | 0.5 |
| associations string -> integer | 100000 | 2234609 | 556.7 | 32.3 | 16.6 | 7.7 | 1.4 | 0.8 |
| associations string -> integer | 1000000 | 22934609 | 9151.7 | 662.2 | 285.7 | 175.6 | 102.7 | 56.0 |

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
