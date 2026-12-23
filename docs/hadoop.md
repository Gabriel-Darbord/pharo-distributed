# Hadoop

There are two ways to work with Hadoop: a pool reads and writes the files of
HDFS, or Hadoop itself starts Pharo as a mapper and a reducer.

This library does not ask YARN for machines, and does not speak the protocol of
Spark.

## Files in HDFS

```smalltalk
root := DsHdfs at: 'http://namenode:9870' user: 'hadoop'.
(root / 'data' / 'hello.txt') writeStreamDo: [ :stream | stream nextPutAll: 'Hello' ].
(root / 'data') children.

((pool linesOf: root / 'data') select: [ :line | line includesSubstring: 'ERROR' ])
	writeLinesTo: root / 'errors'
```

`DsHdfs` answers the root directory. From there everything is a
`FileReference`, as on the disk. The address is that of the web interface of the
name node. The library uses WebHDFS, which Hadoop turns on by default.

- The name node sends each request on to a data node, under the name that this
  data node has in the cluster. Your image and all the workers must reach that
  name.
- A file is written to the disk of this machine first, and sent when the stream
  closes. Before that, nothing is in HDFS.
- There is no Kerberos. The name of the user is only a name: Hadoop believes it.

## Hadoop Streaming

Hadoop can start any command as a mapper or a reducer. A job is a subclass of
`DsStreamingJob` with two methods. This one counts words:

```smalltalk
DsWordCount >> map: aString do: aBlock

	(aString substrings: ' ') do: [ :word | aBlock value: word value: 1 ]

DsWordCount >> reduce: aString values: aStream do: aBlock

	| count |
	count := 0.
	aStream do: [ :each | count := count + each asInteger ].
	aBlock value: aString value: count
```

Between the two steps everything is text. The values that come to `reduce:` are
strings. A key has no tab in it, and neither a key nor a value has an end of
line.

Try the job in your image first. Hadoop is not needed for this:

```smalltalk
DsWordCount new resultOf: #( 'to be or' 'not to be' )
```

Then save the image. The image and its virtual machine must be at the same place
on every node:

```sh
hadoop jar hadoop-streaming.jar \
	-input /words -output /counts \
	-mapper "/pharo/pharo --headless /pharo/my.image hadoop-streaming map DsWordCount" \
	-combiner "/pharo/pharo --headless /pharo/my.image hadoop-streaming reduce DsWordCount" \
	-reducer "/pharo/pharo --headless /pharo/my.image hadoop-streaming reduce DsWordCount"
```

The combiner is optional. It is right only when a reduced value can be reduced
again, as with a sum.

When a job signals an error, the image ends with 1 and Hadoop tries the task
again. The error is in the log of the task.
