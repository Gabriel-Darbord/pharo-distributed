"
I am what one task reads: a part of a collection, or a range of a file. I travel to the worker with the task. My subclasses give their elements to a block.

	(DsCollectionPiece on: #( 1 2 3 )) do: [ :each | Transcript show: each printString; cr ]
"
Class {
	#name : 'DsPiece',
	#superclass : 'Object',
	#category : 'Distributed-Sources',
	#package : 'Distributed',
	#tag : 'Sources'
}

{ #category : 'enumerating' }
DsPiece >> do: aBlock [

	self subclassResponsibility
]

{ #category : 'sending' }
DsPiece >> forTask [
	"Answer what travels with the task."

	^ self
]

{ #category : 'accessing' }
DsPiece >> label [
	"Answer what a list of tasks says of me."

	^ self printString
]
