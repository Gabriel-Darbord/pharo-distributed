"
I am a part of a plan that one task can run from its piece to the end: the source or the exchange that is read, and the steps that follow.
"
Class {
	#name : 'DsBranch',
	#superclass : 'Object',
	#instVars : [
		'leaf',
		'steps'
	],
	#category : 'Distributed-Plan',
	#package : 'Distributed',
	#tag : 'Plan'
}

{ #category : 'instance creation' }
DsBranch class >> leaf: aNode [

	^ self new
		  setLeaf: aNode steps: #(  );
		  yourself
]

{ #category : 'accessing' }
DsBranch >> leaf [

	^ leaf
]

{ #category : 'initialization' }
DsBranch >> setLeaf: aNode steps: anArray [

	leaf := aNode.
	steps := anArray
]

{ #category : 'accessing' }
DsBranch >> steps [

	^ steps
]

{ #category : 'operations' }
DsBranch >> with: aStep [
	"Answer a branch that goes one step further."

	^ self class new
		  setLeaf: leaf steps: (steps copyWith: aStep);
		  yourself
]
