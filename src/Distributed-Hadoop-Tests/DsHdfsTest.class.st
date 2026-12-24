"
I test the files of HDFS. I use a DsFakeHdfs, or a real HDFS when the environment has DISTRIBUTED_TEST_HDFS, the address of its name node. `checks/hadoop` runs me so.
"
Class {
	#name : 'DsHdfsTest',
	#superclass : 'TestCase',
	#instVars : [
		'fake',
		'directory'
	],
	#category : 'Distributed-Hadoop-Tests',
	#package : 'Distributed-Hadoop-Tests'
}

{ #category : 'running' }
DsHdfsTest >> setUp [

	| url |
	super setUp.
	url := OSEnvironment current at: 'DISTRIBUTED_TEST_HDFS' ifAbsent: [
			       fake := DsFakeHdfs start.
			       fake url ].
	directory := (DsHdfs at: url user: 'hadoop') / ('distributed-test-' , UUID new asString)
]

{ #category : 'running' }
DsHdfsTest >> tearDown [

	[ directory ensureDeleteAll ] ensure: [ fake ifNotNil: [ fake stop ] ].
	super tearDown
]

{ #category : 'tests' }
DsHdfsTest >> testBytes [

	| file bytes |
	file := directory / 'bytes'.
	bytes := ((1 to: 100000) collect: [ :each | each * each \\ 256 ]) asByteArray.
	file binaryWriteStreamDo: [ :stream |
			stream
				nextPutAll: (bytes first: 70000);
				nextPut: (bytes at: 70001);
				nextPutAll: (bytes allButFirst: 70001) ].
	self assert: file size equals: 100000.
	self assert: (file binaryReadStreamDo: [ :stream | stream upToEnd ]) equals: bytes
]

{ #category : 'tests' }
DsHdfsTest >> testDirectory [

	(directory / 'a' / 'b') ensureCreateDirectory.
	directory / 'file' writeStreamDo: [ :stream | stream nextPutAll: 'abc' ].
	self assertCollection: (directory children collect: [ :each | each basename ]) hasSameElements: #( 'a' 'file' ).
	self assert: (directory / 'a') isDirectory.
	self assert: (directory / 'file') isFile.
	self deny: (directory / 'other') exists.
	self should: [ directory delete ] raise: DirectoryIsNotEmpty.
	directory ensureDeleteAll.
	self deny: directory exists
]

{ #category : 'tests' }
DsHdfsTest >> testJobReadsAndWrites [

	| pool sums |
	directory / 'in' / 'one.txt' writeStreamDo: [ :stream |
			1 to: 1000 do: [ :each |
					stream
						print: each;
						lf ] ].
	directory / 'in' / 'two.txt' writeStreamDo: [ :stream |
			1001 to: 2000 do: [ :each |
					stream
						print: each;
						lf ] ].
	pool := DsPool workers: 2.
	[
		((pool linesOf: directory / 'in') collect: [ :line | line asInteger * 2 ]) writeLinesTo: directory / 'out'.
		self assert: ((pool linesOf: directory / 'out') collect: [ :line | line asInteger ]) sum equals: 2000 * 2001.
		sums := (directory / 'out') allFiles
			        inject: 0
			        into: [ :sum :file | (file contents lines collect: [ :line | line asInteger ]) sum + sum ].
		self assert: sums equals: 2000 * 2001 ] ensure: [ pool stop ]
]

{ #category : 'tests' }
DsHdfsTest >> testMissingFile [

	self should: [ (directory / 'nothing') readStream ] raise: FileDoesNotExistException
]

{ #category : 'tests' }
DsHdfsTest >> testPartOfAFile [

	| file |
	file := directory / 'file'.
	file writeStreamDo: [ :stream | stream nextPutAll: '0123456789' ].
	file binaryReadStreamDo: [ :stream |
			stream position: 4.
			self assert: stream peek equals: $4 asciiValue.
			self assert: (stream next: 3) asString equals: '456'.
			stream position: 2.
			self assert: (stream next: 20) asString equals: '23456789'.
			self assert: stream atEnd.
			self assert: stream next isNil ]
]

{ #category : 'tests' }
DsHdfsTest >> testRename [

	| file |
	file := directory / 'file'.
	file writeStreamDo: [ :stream | stream nextPutAll: 'abc' ].
	file renameTo: 'other'.
	self deny: (directory / 'file') exists.
	self assert: (directory / 'other') contents equals: 'abc'
]

{ #category : 'tests' }
DsHdfsTest >> testTextAndNamesThatAreNotAscii [

	| word file |
	word := 'h' , (Character value: 233) asString , (Character value: 8364) asString , ' 100% a+b&c'.
	file := directory / word.
	file writeStreamDo: [ :stream | stream nextPutAll: word ].
	self assert: file contents equals: word.
	self assert: (directory children collect: [ :each | each basename ] as: Array) equals: { word }
]

{ #category : 'tests' }
DsHdfsTest >> testWriteOverAFile [

	| file |
	file := directory / 'file'.
	file writeStreamDo: [ :stream | stream nextPutAll: 'longer than the next' ].
	file writeStreamDo: [ :stream | stream nextPutAll: 'short' ].
	self assert: file contents equals: 'short'
]
