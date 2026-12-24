"
I am the beginning of a plan: the pieces of a collection or of files.

	(DsSource label: 'three pieces' pieces: {}) partitionCount
"
Class {
	#name : 'DsSource',
	#superclass : 'DsNode',
	#instVars : [
		'pieces'
	],
	#category : 'Distributed-Plan',
	#package : 'Distributed',
	#tag : 'Plan'
}

{ #category : 'instance creation' }
DsSource class >> label: aString pieces: aCollection [

	^ self new
		  label: aString;
		  setPieces: aCollection asArray;
		  yourself
]

{ #category : 'plan' }
DsSource >> branchesIgnoringKept: aBoolean [

	^ { (DsBranch leaf: self) }
]

{ #category : 'partitions' }
DsSource >> hasFixedOrder [

	^ true
]

{ #category : 'accessing' }
DsSource >> partitionCount [

	^ pieces size
]

{ #category : 'plan' }
DsSource >> piecesIn: aJob [

	^ pieces
]

{ #category : 'accessing' }
DsSource >> reader [

	^ DsReader new
]

{ #category : 'initialization' }
DsSource >> setPieces: anArray [

	pieces := anArray
]
