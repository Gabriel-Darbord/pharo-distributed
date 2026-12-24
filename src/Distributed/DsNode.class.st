"
I am a step of a plan: where a DsCollection gets its elements. I hold the nodes before me, and nothing is computed until a job needs my elements. I stay in this image.

My branches are what a job needs to know: each begins where data is read, from a source or from an exchange, and goes through steps that need no exchange.
"
Class {
	#name : 'DsNode',
	#superclass : 'Object',
	#instVars : [
		'label'
	],
	#category : 'Distributed-Plan',
	#package : 'Distributed',
	#tag : 'Plan'
}

{ #category : 'plan' }
DsNode >> branches [
	"Answer the DsBranch that make my elements, in the order of my partitions."

	^ self branchesIgnoringKept: false
]

{ #category : 'plan' }
DsNode >> branchesIgnoringKept: aBoolean [
	"What is kept makes branches shorter, but it may be gone before a task reads it. Branches that ignore it always lead to a result."

	^ self subclassResponsibility
]

{ #category : 'partitions' }
DsNode >> cut [
	"Answer the DsCut that says in which partition each of my keys is, or nil when nothing says it."

	^ nil
]

{ #category : 'partitions' }
DsNode >> cutBy: aCut [
	"Answer a node with my pairs, cut in this way. Nothing moves when they are already."

	(self hasCurrentCut and: [ self cut = aCut ]) ifTrue: [ ^ self ].
	^ (DsExchange
		   label: aCut label
		   inputs: { self }
		   output: aCut output
		   reader: DsPartsReader new
		   partitions: aCut partitionCount)
		  cut: aCut;
		  yourself
]

{ #category : 'plan' }
DsNode >> exchanges [
	"When I am at the beginning of a branch: what must run before me."

	^ #(  )
]

{ #category : 'partitions' }
DsNode >> hasCurrentCut [
	"Whether the code of now would put my pairs in the partitions where they are. Only what #saved wrote stays when code changes."

	^ true
]

{ #category : 'partitions' }
DsNode >> hasFixedOrder [
	"Whether a partition of mine has its elements in the same order each time that it is computed."

	^ false
]

{ #category : 'accessing' }
DsNode >> kept [
	"What keeps my partitions, or nil."

	^ nil
]

{ #category : 'accessing' }
DsNode >> label [

	^ label
]

{ #category : 'accessing' }
DsNode >> label: aString [

	label := aString
]

{ #category : 'plan' }
DsNode >> nestedBranches [
	"When I am at the beginning of a branch: the branches that the same task computes to get my elements."

	^ #(  )
]

{ #category : 'accessing' }
DsNode >> partitionCount [

	^ self subclassResponsibility
]

{ #category : 'plan' }
DsNode >> piecesIn: aJob [
	"What one task each reads, when I am at the beginning of a branch."

	^ self subclassResponsibility
]

{ #category : 'plan' }
DsNode >> positionsAndPiecesIn: aJob [
	"When I am at the beginning of a branch: answer my pieces, each with its position. A position is always the same for the same elements."

	^ (self piecesIn: aJob) collectWithIndex: [ :each :index | index -> each ]
]

{ #category : 'printing' }
DsNode >> printOn: aStream [

	super printOn: aStream.
	aStream
		nextPut: $(;
		print: self label;
		nextPut: $)
]

{ #category : 'partitions' }
DsNode >> withCurrentCut [
	"Answer a node with my pairs where the code of now puts them, for one that needs the pairs of a key together. It asks when a job begins: code may have changed since the plan was made."

	^ self hasCurrentCut
		  ifTrue: [ self ]
		  ifFalse: [ self cutBy: self cut ]
]
