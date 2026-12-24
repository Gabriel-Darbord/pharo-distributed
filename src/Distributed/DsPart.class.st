"
I am a part of a file that a task wrote: the chunks that belong to one partition. An extent is an array: where the chunk begins, its bytes, its records.
"
Class {
	#name : 'DsPart',
	#superclass : 'Object',
	#instVars : [
		'storage',
		'path',
		'extents'
	],
	#category : 'Distributed-Exchange',
	#package : 'Distributed',
	#tag : 'Exchange'
}

{ #category : 'instance creation' }
DsPart class >> storage: aStorage path: aPath extents: aCollection [

	^ self new
		  setStorage: aStorage path: aPath extents: aCollection asArray;
		  yourself
]

{ #category : 'accessing' }
DsPart >> bytes [

	^ extents inject: 0 into: [ :sum :each | sum + each second ]
]

{ #category : 'accessing' }
DsPart >> extents [

	^ extents
]

{ #category : 'accessing' }
DsPart >> path [

	^ path
]

{ #category : 'reading' }
DsPart >> readerIn: aRun [
	"A file of the storage of the run is read directly, and another one through its worker."

	^ ((aRun hasStorage: storage)
		   ifTrue: [ DsPartReader ]
		   ifFalse: [ DsRemotePartReader ]) on: self in: aRun
]

{ #category : 'accessing' }
DsPart >> rows [

	^ extents inject: 0 into: [ :sum :each | sum + each third ]
]

{ #category : 'initialization' }
DsPart >> setStorage: aStorage path: aPath extents: aCollection [

	storage := aStorage.
	path := aPath.
	extents := aCollection
]

{ #category : 'accessing' }
DsPart >> storage [
	"The identifier of the storage that holds the file. A worker that has the same one reads it itself."

	^ storage
]
