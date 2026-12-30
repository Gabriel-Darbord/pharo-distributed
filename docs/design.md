# How it works

This page is for those who change the library, or who want to know why it does
what it does. The comment of each class says more.

`DsSystem` is what the library needs from the operating system: processes, private
directories, random bytes, libraries, ports. It has a form for Unix, one for macOS and
one for Windows. No other class asks which system it is on.

## A worker

A worker is a copy of the running image. `DsImageCopy` writes the copy to a file
without stopping the image, and says what the copy does when it starts. It starts
no windows and no servers, and keeps none of your processes. So a worker has your
code by construction, and is there in about a tenth of a second.

`DsLauncher` starts it with a limit on its memory. The worker connects to the
pool and says that it is ready. Three processes share its work: one reads what
the pool sends, one sends a sign of life each second, and one runs the task, with
a lower priority. So a task can be cancelled while it runs.

In the pool, one process changes everything: the dispatcher. The others give it
blocks to run, so the state of the pool needs no lock. [Processes that are
stopped](#processes-that-are-stopped) says where there are locks, and why they are not
those of Pharo.

Virtual machines look at their sockets only when the image has nothing to do.
`DsSocketPoller` lets the image do nothing for a moment, again and again, so that
a computation in your image does not hold up the workers.

## What is sent

Tasks, results and records are bytes. Fuel writes most objects. Arrays of simple
records have a format of their own, `DsRecordWriter`, which writes them by
columns and is much faster. [Measurements](measurements.md) says how much.

`DsBlockCheck` reads the code of each block before it leaves. A block that is
right here and wrong there would be hard to find otherwise.

A block shares the variables that its method assigns. A collection may be computed
long after it was made, and a part of it once more when a worker is lost. So
`DsBlockSnapshot` copies each block that a collection gets, with the values that the
variables have at that moment. It copies no other object: a large table that a
hundred collections use would then be there a hundred times.

A block of a Playground is in a method that no class has, which holds each variable
that the Playground made, for example the pool. `DsBlockSnapshot` compiles the source
of such a block alone, so that only the variables that it reads travel with it.

## A job

A collection is a node that knows the nodes before it. When a result is asked
for, `DsJob` cuts these nodes in stages. Inside of a stage, each element goes
through all the steps at once: `collect:` after `select:` makes no collection in
between.

A stage ends at an exchange, where records change partition. Each task writes one
file, with a part for each partition of the next stage. The tasks of the next
stage each read their part of all these files.

- **By hash**, for keys: the partition of a pair comes from the
  `distributedHash` of its key. With `reduceByKey:` a task combines the values of
  each key before it writes them.
- **By range**, for sorts: each task writes sorted runs. A sample of them gives
  the bounds of the partitions. Each task of the next stage merges what the runs
  hold between two bounds.

A task combines values in a `DsKeyTable`: one search for each record, and the pairs
stay in the order in which they came. Combining does not pay when nearly every key
is new. A task sees that after its first records, and writes the next ones as they
are. It looks again after some time, each time a longer one.

The files are on the disk of the worker that wrote them. A worker of the same
machine reads them directly. For others, a `DsDataServer` in each worker sends
them.

### Partitions that are cut already

A node knows its `DsCut`: by which rule its elements were spread, and in how many
partitions. An exchange that asks for the cut that is there already becomes a step
of the same task. A join of two collections with the same cut is one task for each
partition, which reads both sides (`DsAlignedJoinReader`). So a task can have
branches: each side of the join is a chain of steps of its own, which may begin from
a file, a kept partition or an exchange.

## Kept partitions

`keep` puts a `DsKeepStep` in the chain. It writes the elements that go through it in
chunks, as bytes, and lets them go on to the next step. They are bytes for three
reasons: their size is known, another worker or a file can take them as they are,
and a task that changes an object does not change what is kept.

- **In the worker**, `DsKeptStore` holds the chunks and counts them against the
  limit. It puts away what was not used for the longest time, but never for another
  partition of the same collection. A partition that is not complete was never
  there. A task that stops at the first elements keeps nothing: to write a chunk, it
  would have to compute elements that nobody wants.
- **Files** are written once for each partition. A worker reads the file that it has.
  When two workers write the same partition at the same moment, the pool takes the
  first file that it hears of, and the other worker removes its own.
- **In the pool**, `DsKept` knows which partitions there are, and where. The workers
  tell it with each result. It is told about losses in the same way: a task that does
  not find a partition says so, and the job goes on without it.
- **When a job starts**, a partition that is there replaces all the steps before it.
  An exchange that nobody needs any more is not run. When a partition is lost while
  the job runs, the job goes back to the steps, for this partition only.
- **`DsPlacement`** gives a task to the worker that has its data. It waits for that
  worker for one second. Then any worker takes the task, and reads the data through
  the `DsDataServer` of the first.

The number of a `DsKept` says which content is meant. New code gives a new number, so
that no worker can answer with what the old code made.

`saved` is not a step. It is a job that writes the partitions to files in the
directory of the pool, and a new node that reads these files and knows no node before
it. That is what ends the history. What was refused: to save by itself after so many
rounds. It would write large files at a moment that nobody chose.

The files say where the pairs are, and the code of the moment put them there. When
code has changed since, nobody can tell whether it would still put them there. So a
join or a group that relies on the cut of saved pairs asks when its job begins
(`DsNode>>withCurrentCut`), and puts an exchange before itself when code has changed.

## More data than memory

`DsMemory` tells a task when its objects take more than its share. Then it writes
what it holds to files, cut by another hash, and does each part on its own. A
part that is still too large is cut again. A sort has only runs, which it merges.

One thing cannot be cut: the values of a single key for `groupByKey`. They must
fit in the memory of a worker.

## Between machines

`DsTlsHandshake` encrypts a connection with TLS before the first frame. It calls
the OpenSSL that the virtual machine or the system brings, through FFI. The
sockets stay those of Pharo: `DsTlsSession` only turns bytes into other bytes.

The user has one secret and should need nothing else. So both sides make the same
key and the same certificate from it:

1. `scrypt` makes 32 bytes from the secret. This is slow on purpose, against who
   tries many secrets.
2. These bytes are a private key (Ed25519), and the key signs a certificate. No
   part of it depends on the machine or the time, so all sides get the same bytes.
3. Each side shows this certificate and accepts no other one.

TLS checks that who shows a certificate has its key. So each side knows that the
other one knows the secret. The certificate does not say which machine it is, and
no name of a machine is checked.

Only TLS 1.3 is allowed: it has no old cipher to choose by mistake, and a secret
that is found later does not open what was recorded. There are no resumed
sessions. After the handshake of TLS, the older proof with HMAC still runs inside
of it: it gives the role and the name of who connects.

What was refused:

- **The TLS plugin of the virtual machine** (`SqueakSSL`). On a Mac it reaches
  TLS 1.2 at most and takes the certificate of a server from the keychain only. On
  no system can it ask the other side for a certificate or refuse an old protocol,
  and it tells only the name in a certificate, which anybody can copy.
- **A pre-shared key of TLS.** It is made for this case, but OpenSSL then calls
  back into the image during each handshake. That is fragile in an image with many
  processes, and one that is copied while it runs.
- **Files of the user**, with keys and certificates. They have to be made, copied
  to each machine and renewed. The secret already says who may take part, and more
  files would not say it better.
- **The `TLS` package of [pharo-http2](https://github.com/Gabriel-Darbord/pharo-http2)**
  in the place of the classes here. A prototype on its commit `a4e9ac6` passed all
  tests and was about as fast. But it loads far more code than it saves, and many
  functions of OpenSSL that are needed here would still be declared here. Loading
  takes about twice as long and needs the network, and an open connection takes more
  memory. On Windows, an OpenSSL that is installed apart from Pharo would no longer
  be found. And today the library needs nothing but Pharo.

## Processes that are stopped

A time limit or `terminate` can stop a process of the user at any moment, also when it
is inside of the library. [Pools and tasks](tasks.md#stopping-a-process-that-uses-a-pool)
says what is promised then. Three things in Pharo break when that happens:

- **`Mutex`.** A process that a time limit stops while it waits for its turn gives back
  a turn that it never had. From then on two processes can be inside. When the limit
  falls into the end of `critical:`, the turn is never given back.
- **`ensure:`.** A time limit is an exception that comes from another process. It can
  come while the block of the `ensure:` runs, and the rest of that block is then left out.
- **`AtomicSharedQueue`.** A process that is stopped in `nextPut:` can leave the queue
  cut in two. Who reads it then waits for ever.

So the library does not try to survive a stop in the middle of a change. It makes each
change in a process that nobody else knows, and that nobody stops:

- **`DsUndisturbed`** runs a block in such a process, while the process of the user
  waits. When that one is stopped, the block goes on to its end. The priority of the new
  process is higher by one, so the block most often ends before anything else runs.
  `evaluate:thenAlways:` does the work of `ensure:`: the process for the end is there
  from the beginning.
- **`DsLock`** is a `Mutex` that only such processes enter. A block whose process was
  stopped before its turn is left out.
- **`DsQueue`** has no lock. It is a chain, and who adds to it sets one variable. Pharo
  changes the active process only at a message or at a jump back, so no other process
  comes between a comparison with `==` and the assignment after it.

These blocks are short, and they are never those of the user, because nobody could stop
them. A task, or a wait for a result, stays in the process of the user.

A new process for each change costs some microseconds. That is why a task takes as few of
them as it can: for example, a connection with TLS receives and decrypts in one.

What was refused:

- **`H2Lock` of [pharo-http2](https://github.com/Gabriel-Darbord/pharo-http2)**, which
  remembers who holds it. At its commit `f89ab07`, a limit that falls into the end of the
  lock still leaves it taken for ever, as with `Mutex`. The test
  `testIsFreeWhereverATimeLimitFalls` of `DsLockTest` looks for that.
- **To close a connection when a process is stopped in the middle of a message.** The
  worker would be lost, and its work done again, for each time limit that comes too
  early.

[Tests and checks](checks.md#processes-that-are-stopped) says how this is searched for
faults.

## Failures

- A lost task runs again on another worker.
- When a file is lost with its worker, the task that wrote it runs again, and
  then the task that wanted to read it.
- Each attempt has a number. What comes from an attempt that nobody waits for is
  dropped, and its files are removed.
- A task that was cancelled may write a file after its job has ended. So the pool looks
  again when no worker runs a task of that job any more, and removes what is left. The
  process that was stopped does not wait for this.
- A worker that is killed may leave files of a kept collection that was dropped a
  moment before. When the pool loses a worker, it removes the files of all
  collections that it does not know.
- `writeLinesTo:` gives the files their names at the end, so that a failed job
  leaves none. A cancelled task may still make a file. So the job waits until its tasks
  have ended in the workers, and removes the files after that.
- A worker that loses its pool ends itself, and removes the directory of the
  pool. If all of them were killed at once, the next pool on the machine removes
  it.

### When the image of a pool is killed on Windows

On Unix each worker sees that its pool is gone, and the last file goes with the last
of them, because an open file can be deleted. On Windows it cannot. One worker that
hangs would keep its files, and with them the directory.

So the workers of a pool are in one job object of Windows (`DsWindowsJob`). It knows
its processes, with those that a task started. Each worker watches the pool. The first
one that finds it dead ends all the others, then removes the directory, then ends
itself. When all of them hang, the next pool on the machine finds the job by its name,
and does the same.

Three designs were compared. The image of a pool with four busy workers was killed 100
times for each, and what was left was counted three seconds later. Then the same was
done with one of the four workers suspended:

| Design | processes left | files left | processes left, one hangs | files left, one hangs |
| --- | ---: | ---: | ---: | ---: |
| Windows ends the job with the image of the pool | 0 | 779 | 0 | 1593 |
| Each worker watches the pool and ends itself | 28 | 49 | 151 | 196 |
| Both: a worker watches, and ends the others through the job | 0 | 0 | 0 | 0 |

In the first design nobody is left to remove the files. In the second the workers get
in the way of each other when they remove them. With the third, all was gone after
62 ms in the median, and 93 ms at most.

What the library deletes or renames on Windows may be open for a moment more, in a
process that has just ended or in a scanner for viruses. `DsSystem>>insist:` tries again
for some seconds. A kept file that another worker still reads is removed after a later
task.

A task may be cancelled at any moment, also while it opens a file. Then nobody would have
the stream, and nobody could close the file: on Windows its directory would stay. So
`DsRun class>>terminate:` waits until the file is open. The end of the task closes it.

A worker that ends while its task runs stops the task and does not wait for its end. So the
task closes nothing. On Windows the worker therefore closes all files that its own image
has open in the directory, before it removes it: `DsSystem>>removeWithOpenFiles:`. A pool
that stops does the same.

The virtual machine for Windows writes the errors that it prints also to a file of its own,
in the directory for temporary files, and never removes it. That of Pharo 13 does so each
time that it starts. So a copy of the image starts with a temporary directory that does not exist, and
its image puts the right one back before it runs anything:
`DsWindowsStart>>hideTemporaryDirectory`. The errors are in the log of the worker anyway.

A partition must give the same elements when it is computed again, or the job can
mix two versions of it. A block that asks for a random number or for the time
does not promise that. Neither does a file that changes while the job runs.
