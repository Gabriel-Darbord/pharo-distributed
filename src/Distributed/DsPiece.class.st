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

{ #category : 'sending' }
DsPiece >> forTask: aPlacement [
	"Answer what travels with the task. The placement gets the places where the task should run, if I know any."

	^ self forTask
]

{ #category : 'testing' }
DsPiece >> isKept [
	"Whether I am, or hold, a partition that an earlier task kept."

	^ false
]

{ #category : 'enumerating' }
DsPiece >> keepPointsAndIndexesDo: aBlock [
	"I may hold pieces of other branches, where something is kept."

	
]

{ #category : 'accessing' }
DsPiece >> label [
	"Answer what a list of tasks says of me."

	^ self printString
]

{ #category : 'reading' }
DsPiece >> readBy: aReader in: aRun into: aBlock [
	"Give my elements to the block. The reader is that of the source or the exchange that I am a piece of."

	aReader read: self in: aRun into: aBlock
]

{ #category : 'reading' }
DsPiece >> rowsReadOf: anInteger [
	"Answer how many rows count as read when I gave that many elements."

	^ anInteger
]
