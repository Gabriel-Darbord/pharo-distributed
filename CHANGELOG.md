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
- Files in HDFS, and jobs for Hadoop Streaming.
- The progress, the times and the sizes of each job, as text and in the
  inspector.
