# Distributed computing for Pharo

[![Pharo](https://img.shields.io/badge/Pharo-13--15-%23aac9ff.svg)](https://github.com/pharo-project/pharo)
[![CI](https://github.com/Gabriel-Darbord/pharo-distributed/actions/workflows/ci.yml/badge.svg?branch=main&event=push)](https://github.com/Gabriel-Darbord/pharo-distributed/actions/workflows/ci.yml?query=branch%3Amain+event%3Apush)

A Pharo image uses one core. This library gives work to other images: on the
other cores of your machine, and on other machines.

You write the work on collections, as with Spark or Hadoop: `collect:`,
`select:`, `reduceByKey:`, joins, sorts. The library cuts the collections in
partitions, and worker images compute them. When a worker is lost, its work is
done again.

It needs Pharo on macOS, Linux or Windows, and nothing else.

## Example

How many prime numbers end with each digit?

```smalltalk
DsPool workers: 4 do: [ :pool |
	((((pool partition: (1 to: 5000000))
		select: [ :each | each isPrime ])
		collect: [ :prime | (prime \\ 10) -> 1 ])
		reduceByKey: [ :a :b | a + b ]) asDictionary ]
```

It answers a dictionary: 87062 of them end with 1, one with 2, 87216 with 3,
and so on. Four workers did it, each a copy of your image, with your code and
your changes. They end with the pool.

## Install

```smalltalk
Metacello new
	githubUser: 'Gabriel-Darbord' project: 'pharo-distributed' commitish: 'main' path: 'src';
	baseline: 'Distributed';
	load
```

This loads the group `default`. The others are `tests`, `benchmarks`,
`checks`, and `all`. The group `interleavings` has tests that load another project:
[Tests and checks](docs/checks.md) says which.

## When a plain loop is faster

Often. Use a plain loop when the whole work takes less than about a second, or
when the answer is as large as the data. Sending objects to another image and
back then costs more than the work itself.

- **Much computing for each element:** the pool is faster, nearly by the number
  of workers.
- **Much data that changes worker**, as in a sort or a join: faster than a
  plain loop with four workers, and slower with one. The pool is also useful when the
  data does not fit in the memory of one image.
- **The same data again and again**, as in a page rank or a clustering: ask the
  workers to [keep them](docs/keeping.md).
- **Little work or a large answer:** the pool is much slower.

[Measurements](docs/measurements.md) has the figures, the losing cases too.

## What it does not do

- **It does not protect you from who knows the secret.** What goes between
  machines is encrypted, and both sides prove that they know the same secret. But
  who knows it can run any code. Read [Several machines](docs/machines.md) first.
- It does not talk to YARN, and not to a Spark cluster. It reads and writes
  HDFS, and runs Pharo code [with Hadoop Streaming](docs/hadoop.md).
- It was not tried with Hadoop on Windows. The rest runs there, and
  [Windows](docs/windows.md) says what is different.

## Another library may be better

[RemoteRunner](https://github.com/feenkcom/gtoolkit-remoterunner) also runs
tasks in other images. Choose it when you use Glamorous Toolkit, when you want
to run tests or examples in parallel, or when running workers must follow
your code changes. It has no collections in partitions, and no
exchange between them.

[TaskIt](https://github.com/pharo-contributions/taskit) is for processes inside
of one image, which use one core together.

Other works with the same aim, as they were in December 2026:

- [Port and Spa](https://gitlab.soft.vub.ac.be/Marra/spa) came out of research on
  how to debug such programs. They have collections like those of Spark, and run on
  YARN. They were made for Pharo 8, and do not load in Pharo 14.
- [Teamtalk](https://github.com/quentinplessis/Teamtalk) gives tasks to images
  through a server of its own. Its last change is of 2018, and it does not load in
  Pharo 14.
- John B. Thiel [announced](https://lists.squeakfoundation.org/archives/list/squeak-dev@lists.squeakfoundation.org/message/E55U75JJOOYZCA2OEEK3CPNCR3TN4HNK/)
  a new Smalltalk system in June 2026, in which the processes of one image use all
  cores and share its memory. There is nothing to download yet. It is not Pharo, and
  its author says that it will probably not be free.

## Documentation

- [Collections](docs/collections.md): sources, operations, results, and what to
  know about them
- [Keeping a result](docs/keeping.md): when it is faster to keep partitions in
  the workers, and when it is not
- [Pools and tasks](docs/tasks.md): single tasks, what can be sent, memory and
  time limits, lost workers, and what you may stop
- [Several machines](docs/machines.md): how workers join, what is protected,
  and what is not
- [Windows](docs/windows.md): what is different there
- [Hadoop](docs/hadoop.md): HDFS and Hadoop Streaming
- [Seeing a job](docs/jobs.md): progress, times, sizes, and the slowest task
- [How it works](docs/design.md)
- [Measurements](docs/measurements.md)
- [Tests and checks](docs/checks.md): what is compared with DuckDB, Spark and
  Hadoop, and how to run it
- [Changelog](CHANGELOG.md)

## License

[MIT](LICENSE)
