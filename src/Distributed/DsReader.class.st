"
I say how a task reads its piece. The first step of a stage gets its elements from me. I am the reader of the pieces that give their elements themselves; my subclasses read what an exchange wrote.
"
Class {
	#name : 'DsReader',
	#superclass : 'Object',
	#category : 'Distributed-Steps',
	#package : 'Distributed',
	#tag : 'Steps'
}

{ #category : 'accessing' }
DsReader >> deepestLevel [
	"How many times a partition too large for the memory is cut again. When that does not help, its size comes from one key."

	^ 5
]

{ #category : 'operations' }
DsReader >> read: aPiece in: aRun into: aBlock [
	"Give each element of the piece to the block."

	aPiece do: aBlock
]

{ #category : 'accessing' }
DsReader >> smallerPartitions [
	"In how many a partition too large for the memory is cut."

	^ 16
]
