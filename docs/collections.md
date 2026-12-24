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

- **Each result computes from the beginning**, unless you ask for something else.
  When several results need the same collection, send `keep` to it:
  [Keeping a result](keeping.md) says when that is worth it.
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
- **A collection takes the values of these variables when it is made**, not when a
  job runs. You can assign the variable again, for example in the next round of a
  loop: the collection does not change. This is also true for the blocks of a sort
  function, as in `sorted: [ :each | each * sign ] ascending`, and for a block that is
  in a variable. Other objects in the variables are not copied. So do not change such
  an object, as with `at:put:` or `add:`, while you use the collection: a part that is
  computed later would see the change. Make a new object. A block in an array or in
  another object is not copied either.
- **`reduceByKey:` is better than `groupByKey`** when a group is only summed or
  counted. It combines the values before they move, so that much less moves. All
  the values of one key of `groupByKey` must fit in the memory of a worker.
- **Give the smaller collection to `join:` as the argument.** That one is held
  in memory. When it is too large, it is cut in smaller parts, on the disk.
- **Keys are compared with `=`.** Numbers, strings, symbols, characters, dates
  and arrays of them can be keys. To use objects of your own class, define
  `distributedHash` in it: a number that is the same in all images for equal
  objects. `hash` is often not the same in two images.

## The partitions

A partition is what one task computes. By default there are three for each worker,
or the number that `partitionCount:` gives to the pool. A file has more when it is
large. You can choose others:

| Message | Partitions |
| --- | --- |
| `inPartitions: 100` | this many |
| `partitionedByKey` | the pairs with the same key are together |
| `partitionedByKey: 100` | the same, in this many partitions |
| `partitionedByKey: aBlock into: 100` | the block gets the key and answers a whole number. Its rest by 100 says the partition |
| `partitionedBy: aBlock into: 100` | the block gets the whole element. For elements that are no pairs |

**When to change their number.** Fewer partitions, when a `select:` has left little
in each: neighbours are put together, and nothing moves to another worker. More
partitions, when a task has too much to do. Then the elements move. They are spread
one after the other when their order is always the same, and otherwise by the
element itself: equal elements stay together, and their class must understand
`distributedHash`.

**When to cut by key.** An operation on keys needs all pairs of a key in one place.
When they are there already, it moves nothing:

```smalltalk
links := (pool csv: 'links.csv') collect: [ :row | row first -> row second ].
targets := links groupByKey keep.
ranks := targets collectValues: [ :each | 1.0 ].
(targets join: ranks) plan
```

- `reduceByKey:`, `injectByKey:into:combine:`, `groupByKey` and the joins give
  collections that are cut by key. So does `partitionedByKey`.
- `select:`, `reject:`, `collectValues:`, `keep` and `saved` leave the cut as it is.
  `collect:` and `flatCollect:` lose it, because they can change the keys: use
  `collectValues:` when the keys stay.
- A join of two collections that are cut in the same way, in as many partitions,
  reads both where they are. When only one of them is cut, only the other one
  moves.
- Two cuts with a block are the same when the blocks come from the same place in the
  code, and their variables from outside had the same values when the cuts were made.
  Two blocks with the same text at two places in your methods are not the same: keep
  one in a variable, and give it to both. The block must answer the same number for
  equal keys each time.

`plan` says "nothing moves", or "with partitions that are cut in the same way", when
no exchange is needed.

One key with most of the values stays in one partition, whatever you choose. The
report of the job shows such a partition as [skewed](jobs.md).

## The plan

`plan` answers a text that says how a collection would be computed, without
computing it.
