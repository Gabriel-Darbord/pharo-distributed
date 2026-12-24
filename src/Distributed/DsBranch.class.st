"
I am a part of a plan that one task can run from its piece to the end: the source or the exchange that is read, and the steps that follow. My keep points say after which steps the elements are kept, so that a task can begin there.
"
Class {
	#name : 'DsBranch',
	#superclass : 'Object',
	#instVars : [
		'leaf',
		'steps',
		'keepPoints'
	],
	#category : 'Distributed-Plan',
	#package : 'Distributed',
	#tag : 'Plan'
}

{ #category : 'instance creation' }
DsBranch class >> leaf: aNode [

	^ self new
		  setLeaf: aNode steps: #(  ) keepPoints: #(  );
		  yourself
]

{ #category : 'accessing' }
DsBranch >> exchanges [
	"What must run before me."

	^ leaf exchanges
]

{ #category : 'initialization' }
DsBranch >> initialize [

	super initialize.
	steps := #(  ).
	keepPoints := #(  )
]

{ #category : 'accessing' }
DsBranch >> keepPoints [
	"In the order of the steps."

	^ keepPoints
]

{ #category : 'instance creation' }
DsBranch >> keeping: aKeepPoint [
	"Answer a branch whose elements are kept there."

	^ self class new
		  setLeaf: leaf steps: steps keepPoints: (keepPoints copyWith: aKeepPoint);
		  yourself
]

{ #category : 'accessing' }
DsBranch >> leaf [

	^ leaf
]

{ #category : 'accessing' }
DsBranch >> partitionCount [
	"How many pieces I have, at most."

	^ leaf partitionCount
]

{ #category : 'accessing' }
DsBranch >> positionsAndPiecesIn: aJob [

	^ leaf positionsAndPiecesIn: aJob
]

{ #category : 'initialization' }
DsBranch >> setLeaf: aNode steps: anArray keepPoints: anotherArray [

	leaf := aNode.
	steps := anArray.
	keepPoints := anotherArray
]

{ #category : 'accessing' }
DsBranch >> steps [

	^ steps
]

{ #category : 'instance creation' }
DsBranch >> with: aStep [
	"Answer a branch that goes one step further."

	^ self class new
		  setLeaf: leaf steps: (steps copyWith: aStep) keepPoints: keepPoints;
		  yourself
]
