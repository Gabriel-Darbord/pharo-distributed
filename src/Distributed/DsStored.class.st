"
I am what a task answers after it has cut its pairs for an exchange: the file, and the extents of each partition in it.
"
Class {
	#name : 'DsStored',
	#superclass : 'Object',
	#instVars : [
		'storage',
		'path',
		'partitions'
	],
	#category : 'Distributed-Exchange',
	#package : 'Distributed',
	#tag : 'Exchange'
}

{ #category : 'instance creation' }
DsStored class >> storage: aStorage path: aPath partitions: anArray [

	^ self new
		  setStorage: aStorage path: aPath partitions: anArray;
		  yourself
]

{ #category : 'accessing' }
DsStored >> partsAt: anInteger [
	"Answer what I hold of a partition: an array with one DsPart, or none."

	| extents |
	extents := partitions at: anInteger.
	^ extents isEmpty
		  ifTrue: [ #(  ) ]
		  ifFalse: [ { (DsPart storage: storage path: path extents: extents) } ]
]

{ #category : 'accessing' }
DsStored >> path [

	^ path
]

{ #category : 'initialization' }
DsStored >> setStorage: aStorage path: aPath partitions: anArray [

	storage := aStorage.
	path := aPath.
	partitions := anArray
]

{ #category : 'accessing' }
DsStored >> storage [

	^ storage
]
