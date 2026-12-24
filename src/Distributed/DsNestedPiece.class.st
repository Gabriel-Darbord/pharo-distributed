"
I am several pieces that one task reads: see DsNestedLeaf. In the image of the pool they are DsStagePieces, and DsTaskPieces in what travels with the task.
"
Class {
	#name : 'DsNestedPiece',
	#superclass : 'DsPiece',
	#instVars : [
		'pieces'
	],
	#category : 'Distributed-Jobs',
	#package : 'Distributed',
	#tag : 'Jobs'
}

{ #category : 'instance creation' }
DsNestedPiece class >> pieces: aCollection [

	^ self new
		  setPieces: aCollection asArray;
		  yourself
]

{ #category : 'sending' }
DsNestedPiece >> forTask: aPlacement [
	"All or nothing: answer nil when one of the pieces has nothing to begin from."

	| forTask |
	forTask := pieces collect: [ :each | (each forTask: aPlacement) ifNil: [ ^ nil ] ].
	^ self class pieces: forTask
]

{ #category : 'testing' }
DsNestedPiece >> isKept [

	^ pieces anySatisfy: [ :each | each isKept ]
]

{ #category : 'enumerating' }
DsNestedPiece >> keepPointsAndIndexesDo: aBlock [

	pieces do: [ :each | each keepPointsAndIndexesDo: aBlock ]
]

{ #category : 'accessing' }
DsNestedPiece >> label [

	pieces ifEmpty: [ ^ 'nothing' ].
	^ (', ' join: ((pieces first: (pieces size min: 2)) collect: [ :each | each label ])) , (pieces size > 2
		   ifTrue: [ ', and {1} more pieces' format: { (pieces size - 2) } ]
		   ifFalse: [ '' ])
]

{ #category : 'accessing' }
DsNestedPiece >> pieces [

	^ pieces
]

{ #category : 'reading' }
DsNestedPiece >> rowsReadOf: anInteger [
	"The rows count where each of my pieces is read."

	^ 0
]

{ #category : 'initialization' }
DsNestedPiece >> setPieces: anArray [

	pieces := anArray
]
