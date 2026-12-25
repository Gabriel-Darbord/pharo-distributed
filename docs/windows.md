# Windows

A pool works on Windows as it does on macOS and Linux. The messages are the same,
and so are the answers. A job that was written on Linux runs on Windows without a
change, when the paths in it are right for both.

What works:

- all that the pages on [collections](collections.md), [tasks](tasks.md),
  [kept results](keeping.md) and [jobs](jobs.md) say,
- lost workers: what they did is done again, and nothing stays when the image of the
  pool is killed,
- workers on [several machines](machines.md), with the same encryption.

This page says what is different.

## The path of the directory for the workers

A worker starts from a copy of your image. The virtual machine of Pharo cannot
write or start an image whose path is longer than 259 bytes in UTF-8. The
directory of a pool is by default in that of Windows for temporary files, whose
path is short enough. When yours is too long, the pool does not start, and the
error says how long the path may be. Choose another directory:

```smalltalk
pool storageIn: 'D:\work' asFileReference
```

Spaces and letters outside ASCII are allowed. A letter such as `é` takes two bytes,
and one of Japanese three. This limit is for the images only: the files of your data
may have longer paths.

## Files that are open elsewhere

Windows lets nobody delete or rename a file while a program has it open. This can
be a scanner for viruses, or another image that reads the file. The library tries
again for three seconds. Then it signals the error of the file, or, for a file of
its own that nobody needs, leaves it and tries again later.

So close the streams that you open in a task. On the other systems an open file can
be deleted, and the mistake is not seen. When a pool or a worker ends, it closes the
files that are still open in its own directory, and removes them.

The virtual machine of Pharo 13 writes a small file `pharo-<number>.log` in the directory
for temporary files each time that it starts, for your own image too. The library prevents
it for the workers that are copies of your image, but not for an image that you name with
`imageFile:`, nor for one that you start on another machine.

## Several machines

- **The firewall** of Windows asks whether Pharo may use the network when a pool
  or a worker opens a port for other machines. Without the permission, no worker
  can join. A pool with local workers only listens on `127.0.0.1`, and nobody asks.
- **OpenSSL** comes with the virtual machine. When there is none next to it, the
  library looks for one that was installed in the usual directories. Windows has none
  of its own. When there is none at all, a pool that waits for other machines does not
  start, and the error says what to install. There is never a connection without
  encryption instead of one with it.
- **A worker that finds no pool** at the port sees it later than on the other
  systems: the virtual machine does not say that Windows refused the connection. The
  worker waits until the time limit of this attempt is over, and then tries again.

## Time

A small task costs more than on the other systems, because the virtual machine takes
longer to wake an image that waits for the network. Tasks that last a tenth of a second
or more do not notice it. The start of the workers and the exchange of data are as fast
as the rest of Pharo is on Windows. [Measurements](measurements.md#on-windows) has the
figures.

## What was not tried

- One pool with workers on Windows and on another system.
- Hadoop Streaming starts Pharo on the nodes of a cluster. This was only tried on
  Linux.
- HDFS was only tried from Linux. The code that asks for the files is the same on
  each system.
- Windows on ARM.
