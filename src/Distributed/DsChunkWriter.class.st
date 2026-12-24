"
I append chunks of records to a file and answer where they are. I learn from each chunk how many records make about 128 kilobytes.
"
Class {
	#name : 'DsChunkWriter',
	#superclass : 'Object',
	#instVars : [
		'run',
		'file',
		'stream',
		'position',
		'chunkSize',
		'isSpill'
	],
	#category : 'Distributed-Exchange',
	#package : 'Distributed',
	#tag : 'Exchange'
}

{ #category : 'accessing' }
DsChunkWriter class >> bytesWanted [
	"How large a chunk should be: large enough that its header and its place in the lists are nothing, small enough that a task can hold one of each partition."

	^ 128 * 1024
]

{ #category : 'evaluating' }
DsChunkWriter class >> in: aRun [

	^ self new
		  setRun: aRun;
		  yourself
]

{ #category : 'accessing' }
DsChunkWriter class >> sizeAfter: count bytes: size [
	"How many records the next chunk should have when that many of them made as many bytes."

	^ (self bytesWanted * count // size max: 16) min: 4096
]

{ #category : 'accessing' }
DsChunkWriter >> chunkSize [
	"How many records the next chunk should have."

	^ chunkSize
]

{ #category : 'operations' }
DsChunkWriter >> close [
	"What I wrote is in the file from now on."

	stream ifNil: [ ^ self ].
	run close: stream.
	stream := nil
]

{ #category : 'accessing' }
DsChunkWriter >> file [

	^ file
]

{ #category : 'testing' }
DsChunkWriter >> isEmpty [

	^ file isNil
]

{ #category : 'accessing' }
DsChunkWriter >> isSpill: aBoolean [
	"Whether the file only helps this task and is no result."

	isSpill := aBoolean
]

{ #category : 'writing' }
DsChunkWriter >> learnFrom: count bytes: size [

	chunkSize := self class sizeAfter: count bytes: size
]

{ #category : 'operations' }
DsChunkWriter >> open [

	file := run newFile.
	DsRun open: [ stream := run closeAtEnd: file binaryWriteStream ]
]

{ #category : 'initialization' }
DsChunkWriter >> setRun: aRun [

	run := aRun.
	position := 0.
	chunkSize := 256.
	isSpill := false
]

{ #category : 'operations' }
DsChunkWriter >> write: anArray [
	"Answer the extent of the chunk."

	| bytes extent |
	stream ifNil: [ self open ].
	bytes := DsSerializer bytesOf: anArray.
	stream nextPutAll: bytes.
	extent := {
		          position.
		          bytes size.
		          anArray size }.
	position := position + bytes size.
	isSpill
		ifTrue: [ run counters addBytesSpilled: bytes size ]
		ifFalse: [ run counters addBytesWritten: bytes size ].
	self learnFrom: anArray size bytes: bytes size.
	^ extent
]
