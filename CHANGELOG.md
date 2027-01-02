# Changelog

## Unreleased

- A pool of workers on this machine, `DsPool`. Each worker is a copy of the
  running image, in its own process.
- Tasks: `submit:` runs a block in a worker and answers a future. A block that
  would do something else in another image is refused before it leaves.
- Collections in partitions, `DsCollection`: `collect:`, `select:`,
  `flatCollect:`, `reduceByKey:`, `groupByKey`, joins, sorts, and text and CSV
  files.
- Exchanges between partitions that may be larger than the memory.
- Lost workers are replaced, and what they did is done again.
- Workers on other machines, with a shared secret. All that goes between the
  machines is encrypted with TLS 1.3, and both sides prove that they know the
  secret. `listenUnprotectedOn:port:secret:` and `--unprotected` do without.
- Kept results: `keep` and `keepInMemory` let the workers keep the partitions of a
  collection for later jobs, up to a limit of memory. Tasks go where their data are.
  `saved` writes a result to files, so that a program with many rounds does not carry
  its whole history.
- Partitions that you choose: `inPartitions:`, `partitionedByKey`,
  `partitionedByKey:into:`, `partitionedBy:into:`. A join or a `reduceByKey:` of
  collections that are already cut by key moves nothing.
- Files in HDFS, and jobs for Hadoop Streaming.
- The progress, the times and the sizes of each job, as text and in the
  inspector.
- What is kept, where, how large and how often used: `pool keptReport`. The report
  of a job names a stage where one task has much more data than the others.
- A faster exchange by key: records are combined, written and read in about a third
  of the time.
- Pools on Windows, with the same messages and the same answers as on macOS and
  Linux. When the image of a pool is killed there, the workers end each other and
  remove the files. [Windows](docs/windows.md) says what is different.
- When a pool cannot listen on a port, the error names the port and the reason.
- A process that uses a pool may be stopped at any moment, by a time limit or by
  `terminate`. Before, two processes could then be inside of one lock, a message could be
  sent in part, and a pool or files of a job could stay behind. [Pools and
  tasks](docs/tasks.md#stopping-a-process-that-uses-a-pool) says what happens now.
- The searches for races also cover several actions that wait for a future while it ends
  or is cancelled, and a queue that is emptied while two processes fill it. One has
  processes of different priorities, and finds a future that ends without its lock. [Tests
  and checks](docs/checks.md#tests) says how they show that they find a fault, and how to
  search longer.
