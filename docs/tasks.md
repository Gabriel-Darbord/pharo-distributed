# Pools and tasks

A `DsPool` is a set of workers. A worker is a Pharo image in a process of its
own, which stays alive between tasks and runs one task at a time.

## A pool

```smalltalk
pool := DsPool workers: 4.
(pool submit: [ 1000 factorial ]) value.
pool stop
```

`DsPool workers: 4 do: [ :pool | … ]` stops the pool at the end of the block,
also when an error ends it.

One worker for each core is enough. More of them only take memory. To choose
more than the number of workers, make the pool first and start it afterwards:

```smalltalk
pool := DsPool new
	workerCount: 4;
	memoryLimit: 1024 * 1024 * 1024;
	start
```

- `memoryLimit:` is the memory of one worker in bytes, with the copy of your
  image that it holds.
- `keptMemory:` is how much of it each worker may use for
  [kept results](keeping.md).
- `storageIn:` chooses the directory for the files of the workers. By default it
  is that of the system for temporary files. On some machines that one is small
  or in memory. On Windows its path [must not be too long](windows.md).
- `imageFile:` starts the workers from another image than yours. It must have
  the library and the same code. This is useful when your image holds much data
  that the workers do not need.

The workers are copies of your image, so they have your code, with the changes
that you did not save. When you change code, the pool notices it before the next
task and replaces the workers by new copies.

The pool ends with your image. When your image is killed, the workers see it,
end, and remove their files.

## A task

```smalltalk
future := pool submit: [ :a :b | a + b ] withArguments: #( 1 2 ).
future isDone.
future value
```

`value` waits for the result. `valueWithin: 5 seconds` waits no longer than
that. `cancel` ends the task. `whenDone:` runs a block when the result is there.

When the task fails, `value` signals a `DsRemoteError`. It has the name of the
class of the error, its text, and the stack of the worker as a text.

A task should last a tenth of a second or more. Sending it is quick, but it is
work too.

## What can be sent

A task and its result travel as bytes. The other image gets copies.

**A block** can be sent when it means the same in another image. The library
reads its code first, and signals a `DsNotSendable` with the reason when the
block

- uses `self`, `super`, `thisContext` or an instance variable;
- returns from its method with `^`;
- assigns a variable that is defined outside of it.

A block may read the variables around it. A task gets the values that they have when
it is sent. A [collection](collections.md) keeps the values that they have when the
collection is made. Put the value of an instance variable in a temporary variable first:

```smalltalk
limit := self limit.
collection select: [ :each | each < limit ]
```

**An object** can be sent, with all that it holds, unless there is one of these
in it: a process, a semaphore or another lock, a delay, an open file or stream, a
socket, memory outside of the image, a pool or a future. Send the reference of a
file, not its stream.

Classes and other globals are not copied: the worker uses its own.

## When something goes wrong

- **A task signals an error:** it is not tried again. A job stops at the first
  such error.
- **A worker ends or is killed:** another one takes its place, and the task runs
  again. In a job, the files that the lost worker wrote are made again when they
  are needed. A task that has lost several workers fails with a `DsWorkersLost`:
  it is probably the task that ends them. `lossLimit:` says how many.
- **A task needs more memory than the limit:** its worker ends, as above. The
  sorts and the exchanges of collections write to the disk before that. A block
  of yours can still ask for too much.
- **A worker says nothing:** each worker sends a sign of life each second. When
  none comes for the duration of `silenceLimit:`, the worker is ended and counts
  as lost. One call to a primitive or to a C function that takes longer than that
  looks the same: raise the limit for such work.
- **A task of a collection takes too long:** without a limit, it keeps its
  worker. `taskTimeLimit:` sets one.
- **A task of a collection is much later than the others:** when a worker is
  free, it tries the task too, and the first result counts.
  `pool secondAttempts` says how often this happened.

`pool lostWorkers` has a text for each lost worker, with the last lines that it
printed. When a virtual machine crashes, it also writes a `crash.dmp` in the
working directory.

## Without waiting

`value` and `asArray` stop only the process that sends them. When you run them in
a Playground, the windows stay alive and show the progress. You can also go on
with something else:

```smalltalk
future := pool inBackground: [ (pool linesOf: 'words.txt') size ].
future value
```

## Stopping a process that uses a pool

You may stop any process of yours that uses a pool, at any moment: with a time limit,
with `terminate`, or by closing the debugger. The pool and its connections stay whole,
and the other processes go on.

```smalltalk
[ (pool linesOf: 'words.txt') asArray ]
	valueWithin: 5 seconds
	onTimeout: [ #(  ) ]
```

What then happens depends on what the process was doing:

| The process was | What happens |
| --- | --- |
| waiting for the result of a collection, such as `asArray` or `size` | The job stops and its tasks are cancelled. Its files are removed when these tasks have ended. |
| waiting for the `value` of a future | The task goes on, and others can still ask for the value. Send `cancel` to the future to end the task. |
| in `submit:` | The task was given to the pool or it was not. Nobody has its future, so its result is lost. |
| in `writeLinesTo:` | All the files are there with their names, or none. |
| in `saved` | The files that are there already are removed. When all of them were there, they go with the next garbage collection. |
| in the block of `DsPool workers: 4 do:` | The pool stops. |
| in `start` of a pool | The pool runs, or it leaves nothing. |
| in `stop` of a pool | The pool still stops as a whole. |

- **The limit is not exact.** The process first cleans up. This takes some
  milliseconds most of the time. It takes seconds when a pool starts or stops, or when
  a task does not stop at once.
- **Prefer `workers:do:`** when the limit is around the whole use of a pool. After
  `pool := DsPool workers: 4` the limit can come when the pool runs and the variable
  does not have it yet. Then nobody can send it `stop`. It ends with your image.
- **Leave the processes of the library alone.** They have names such as
  `Dispatcher of a pool` in the process browser. When you end one of them, its pool
  does not work any more.
- **Your own blocks get no such care.** When a process of yours is stopped inside of a
  `Mutex` of your own, that lock has the limits of Pharo.
