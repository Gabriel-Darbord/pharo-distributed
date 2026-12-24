"
I write the elements as lines, for DsLineOutput.
"
Class {
	#name : 'DsLineTarget',
	#superclass : 'DsTarget',
	#instVars : [
		'file',
		'stream',
		'count'
	],
	#category : 'Distributed-Steps',
	#package : 'Distributed',
	#tag : 'Steps'
}

{ #category : 'accessing' }
DsLineTarget >> adder [

	^ [ :each |
		  count := count + 1.
		  stream
			  nextPutAll: each asString utf8Encoded;
			  nextPut: 10 ]
]

{ #category : 'operations' }
DsLineTarget >> finish [

	run close: stream.
	run keep: file.
	run counters rowsWritten: count.
	^ file basename
]

{ #category : 'operations' }
DsLineTarget >> open [

	count := 0.
	file := run temporary: (output createFileFor: run).
	DsRun open: [ stream := run closeAtEnd: file binaryWriteStream ]
]
