# Collections in partitions

A `DsCollection` stands for elements that the workers compute. It holds none of
them. It knows how to get them.

```smalltalk
pool := DsPool workers: 4.
lines := pool linesOf: 'book.txt' asFileReference.
counts := ((lines flatCollect: [ :line | line substrings ])
	collect: [ :word | word -> 1 ])
	reduceByKey: [ :a :b | a + b ].
(counts sorted: [ :a :b | a value >= b value ]) first: 10.
pool stop
```

Only the line with `first:` computes something. The messages before it answer
new collections, and cost nothing.

## Where the elements come from

| Message to the pool | Elements |
| --- | --- |
| `partition: aCollection` | those of the collection. Of an interval, only the bounds travel |
| `partition: aCollection into: count` | the same, in this many partitions |
| `linesOf: aFileOrDirectory` | the lines of a text in UTF-8 |
| `linesOf: aFileOrDirectory encoding: #latin1` | the same in another encoding, but not in UTF-16 |
| `csv: aFileOrDirectory` | the rows of a CSV file, as arrays of strings |
| `csv: aFileOrDirectory format: aCsvFormat` | the rows, with the columns that you name, converted |

The workers read the files themselves. A large file is cut in pieces. Of a
directory, the files whose names begin with `.` or `_` are left out.

`DsCsvFormat` says how a line becomes a row:

```smalltalk
format := DsCsvFormat new
	hasHeader: true;
	column: 1 as: #integer;
	column: 4 as: #float;
	column: 2 as: [ :text | text asUppercase ];
	yourself.
(pool csv: 'sales.csv' format: format) asArray
```

The types are `#string`, `#integer`, `#float`, `#decimal` and `#date`. A record
is one line: a quoted field that holds an end of line signals an error.

## What makes another collection

For any elements: `collect:`, `select:`, `reject:`, `flatCollect:`,
`collectPartitions:`, `distinct`, `sorted`, `sorted:`, `groupBy:`, and `,` for
the elements of two collections.

For pairs, which are associations of a key and a value: `keys`, `values`,
`collectValues:`, `reduceByKey:`, `injectByKey:into:combine:`, `groupByKey`,
`join:`, `leftJoin:`, `rightJoin:`, `fullJoin:` and `cogroup:`.

## What computes

`asArray`, `asOrderedCollection`, `asSet`, `asBag`, `asDictionary`, `size`,
`isEmpty`, `count:`, `sum`, `sum:`, `min`, `max`, `first`, `first:`, `reduce:`,
`inject:into:combine:` and `writeLinesTo:`.

`asArray` and those like it bring all the elements to your image. Make the
collection small first, or write it with `writeLinesTo:`, which makes one file
for each partition. The files get their names when all of them are complete.

Without a sort, `first:` answers some elements, not always the same.

## What to know

- **Each result computes from the beginning.** Nothing is kept from one result
  to the next. To use a result twice, write it to files, or get it with
  `asArray` when it is small.
- **A block may run more than once for the same element.** This happens when a
  worker is lost, or when a task is late and a second worker tries it too. The
  result counts once. A block that writes to a database or sends a message does
  so each time.
- **The elements have no order**, unless they are sorted or come from a source
  without an exchange. What you give to `reduce:` and `reduceByKey:` must not
  depend on the order.
- **The blocks run in other images.** They read a copy of the variables around
  them. They cannot change them, and cannot use `self`, `super`, an instance
  variable or `^`. [Pools and tasks](tasks.md) says what can be sent.
- **`reduceByKey:` is better than `groupByKey`** when a group is only summed or
  counted. It combines the values before they move, so that much less moves. All
  the values of one key of `groupByKey` must fit in the memory of a worker.
- **Give the smaller collection to `join:` as the argument.** That one is held
  in memory. When it is too large, it is cut in smaller parts, on the disk.
- **Keys are compared with `=`.** Numbers, strings, symbols, characters, dates
  and arrays of them can be keys. To use objects of your own class, define
  `distributedHash` in it: a number that is the same in all images for equal
  objects. `hash` is often not the same in two images.
- **There is no message to change the number of partitions.** Say it at the
  source, or for the whole pool with `partitionCount:`.

`plan` answers a text that says how a collection would be computed, without
computing it.
