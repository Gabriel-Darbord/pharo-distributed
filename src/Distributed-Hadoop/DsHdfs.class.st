"
I answer the root directory of an HDFS. From there everything is a FileReference, as on the disk.

	root := DsHdfs at: 'http://localhost:9870' user: 'hadoop'.
	(root / 'data' / 'hello.txt') writeStreamDo: [ :stream | stream nextPutAll: 'Hello' ].
	(root / 'data') children.

	((pool linesOf: root / 'data') select: [ :line | line includesSubstring: 'ERROR' ])
		writeLinesTo: root / 'errors'

The address is that of the web interface of the name node.
"
Class {
	#name : 'DsHdfs',
	#superclass : 'Object',
	#category : 'Distributed-Hadoop-Files',
	#package : 'Distributed-Hadoop',
	#tag : 'Files'
}

{ #category : 'instance creation' }
DsHdfs class >> at: aString [
	"For an HDFS that takes requests without a user name."

	^ self at: aString user: nil
]

{ #category : 'instance creation' }
DsHdfs class >> at: aString user: aNameOrNil [

	^ (FileSystem store: (DsHdfsStore client: (DsHdfsClient url: aString user: aNameOrNil))) root
]
