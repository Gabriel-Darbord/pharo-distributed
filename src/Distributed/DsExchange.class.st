"
I move the elements of the nodes before me between partitions, so that the pairs of one key come together. Each task before me writes a file, cut in as many parts as I have partitions; each task after me reads its part of every file.

A join has two nodes before it, any other exchange has one.
"
Class {
	#name : 'DsExchange',
	#superclass : 'DsNode',
	#instVars : [
		'inputs',
		'reader',
		'partitionCount',
		'output',
		'cut'
	],
	#category : 'Distributed-Plan',
	#package : 'Distributed',
	#tag : 'Plan'
}

{ #category : 'instance creation' }
DsExchange class >> label: aString inputs: nodes output: anOutput reader: aReader partitions: anInteger [

	^ self new
		  label: aString;
		  setInputs: nodes
		  output: anOutput
		  reader: aReader
		  partitions: anInteger;
		  yourself
]

{ #category : 'plan' }
DsExchange >> branchesIgnoringKept: aBoolean [

	^ { (DsBranch leaf: self) }
]

{ #category : 'partitions' }
DsExchange >> cut [

	^ cut
]

{ #category : 'partitions' }
DsExchange >> cut: aCut [
	"Where my pairs go, for a later exchange that would send them to the same places."

	cut := aCut
]

{ #category : 'plan' }
DsExchange >> exchanges [

	^ { self }
]

{ #category : 'accessing' }
DsExchange >> inputs [

	^ inputs
]

{ #category : 'accessing' }
DsExchange >> output [
	"What the tasks before me do with their elements."

	^ output
]

{ #category : 'accessing' }
DsExchange >> partitionCount [

	^ partitionCount
]

{ #category : 'private' }
DsExchange >> partsAt: index of: stored [

	^ stored flatCollect: [ :each | each partsAt: index ]
]

{ #category : 'plan' }
DsExchange >> piecesIn: aJob [
	"The tasks before me have ended. Answer what each of my partitions reads."

	| stored |
	stored := (aJob stagesFor: self) collect: [ :each | each values ].
	^ (1 to: partitionCount) collect: [ :index |
			  DsPartsPiece parts: (self partsAt: index of: stored first) others: (stored size > 1
					   ifTrue: [ self partsAt: index of: stored second ]
					   ifFalse: [ #(  ) ]) ]
]

{ #category : 'accessing' }
DsExchange >> reader [

	^ reader
]

{ #category : 'initialization' }
DsExchange >> setInputs: nodes output: anOutput reader: aReader partitions: anInteger [

	inputs := nodes.
	output := anOutput.
	reader := aReader.
	partitionCount := anInteger
]
