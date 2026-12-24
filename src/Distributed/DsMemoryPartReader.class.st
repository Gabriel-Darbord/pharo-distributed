"
I read the chunks of a DsMemoryPart, from the memory of my own worker, or from that of the one that holds it.
"
Class {
	#name : 'DsMemoryPartReader',
	#superclass : 'Object',
	#instVars : [
		'run',
		'part',
		'data',
		'position'
	],
	#category : 'Distributed-Keeping',
	#package : 'Distributed',
	#tag : 'Keeping'
}

{ #category : 'instance creation' }
DsMemoryPartReader class >> on: aMemoryPart in: aRun [

	^ self new
		  setPart: aMemoryPart run: aRun;
		  yourself
]

{ #category : 'testing' }
DsMemoryPartReader >> atEnd [

	^ position >= part chunkCount
]

{ #category : 'reading' }
DsMemoryPartReader >> close [

	data := nil
]

{ #category : 'reading' }
DsMemoryPartReader >> next [
	"Answer the records of the next chunk."

	| bytes |
	position := position + 1.
	bytes := data ifNil: [ (run chunk: position of: part) ifNil: [ self signalMissing ] ] ifNotNil: [ data chunkAt: position ].
	run counters addBytesRead: bytes size.
	^ DsSerializer objectFrom: bytes
]

{ #category : 'initialization' }
DsMemoryPartReader >> setPart: aPart run: aRun [

	part := aPart.
	run := aRun.
	position := 0.
	(run keptStore isPlace: part holder) ifTrue: [ data := (run keptStore dataOf: part) ifNil: [ self signalMissing ] ]
]

{ #category : 'private' }
DsMemoryPartReader >> signalMissing [

	DsMissingKept new
		part: part;
		signal
]
