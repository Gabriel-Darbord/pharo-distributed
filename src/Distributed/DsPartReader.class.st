"
I read the chunks of a DsPart, one after the other, from its file.
"
Class {
	#name : 'DsPartReader',
	#superclass : 'Object',
	#instVars : [
		'run',
		'part',
		'stream',
		'index'
	],
	#category : 'Distributed-Exchange',
	#package : 'Distributed',
	#tag : 'Exchange'
}

{ #category : 'instance creation' }
DsPartReader class >> on: aPart in: aRun [

	^ self new
		  setPart: aPart run: aRun;
		  yourself
]

{ #category : 'testing' }
DsPartReader >> atEnd [

	^ index >= part extents size
]

{ #category : 'private' }
DsPartReader >> bytesFrom: position size: size [

	stream ifNil: [ DsRun open: [ stream := part path asFileReference binaryReadStream ] ].
	stream position: position.
	^ stream next: size
]

{ #category : 'operations' }
DsPartReader >> close [

	stream ifNotNil: [ stream close ].
	stream := nil
]

{ #category : 'reading' }
DsPartReader >> next [
	"Answer the records of the next chunk."

	| extent bytes |
	index := index + 1.
	extent := part extents at: index.
	bytes := [ self bytesFrom: extent first size: extent second ]
		         on: FileException
		         do: [ :error | self signalMissing ].
	bytes size = extent second ifFalse: [ self signalMissing ].
	run counters addBytesRead: bytes size.
	^ DsSerializer objectFrom: bytes
]

{ #category : 'initialization' }
DsPartReader >> setPart: aPart run: aRun [

	part := aPart.
	run := aRun.
	index := 0
]

{ #category : 'private' }
DsPartReader >> signalMissing [
	"It may be a file where my own worker keeps a partition."

	run keptStore ifNotNil: [ :store | store forgetFile: part path ].
	DsMissingData new
		storage: part storage path: part path;
		signal
]
