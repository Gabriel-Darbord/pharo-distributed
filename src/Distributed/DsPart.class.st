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
DsPart >> extents [

	^ extents
]

{ #category : 'accessing' }
DsPart >> path [

	^ path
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
