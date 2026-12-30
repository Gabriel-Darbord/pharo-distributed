"
I keep the partitions of the node before me in the workers. While all of them are there I am the beginning of a plan, and nothing before me runs. When some are missing, my branches are those of the node before me with a DsKeepStep: each task begins from what is there, and keeps what is not.

I am what the user holds, through a DsCollection. When nobody holds me any more, what was kept is dropped.
"
Class {
	#name : 'DsKeptNode',
	#superclass : 'DsNode',
	#instVars : [
		'input',
		'kept',
		'count'
	],
	#category : 'Distributed-Plan',
	#package : 'Distributed',
	#tag : 'Plan'
}

{ #category : 'instance creation' }
DsKeptNode class >> input: aNode kept: aKept [

	^ self new
		  setInput: aNode kept: aKept;
		  yourself
]

{ #category : 'plan' }
DsKeptNode >> branchesIgnoringKept: aBoolean [

	| offset |
	kept isDropped ifTrue: [ ^ input branchesIgnoringKept: aBoolean ].
	(aBoolean not and: [ kept isComplete ]) ifTrue: [
		^ { ((DsBranch leaf: self) keeping: (DsKeepPoint kept: kept offset: 0 stepIndex: 0)) } ].
	offset := 0.
	^ (input branchesIgnoringKept: aBoolean) collect: [ :each |
			  | branch |
			  branch := each with: (kept stepAt: offset).
			  aBoolean ifFalse: [ branch := branch keeping: (DsKeepPoint kept: kept offset: offset stepIndex: branch steps size) ].
			  offset := offset + each partitionCount.
			  branch ]
]

{ #category : 'partitions' }
DsKeptNode >> cut [

	^ input cut
]

{ #category : 'partitions' }
DsKeptNode >> hasCurrentCut [

	^ input hasCurrentCut
]

{ #category : 'partitions' }
DsKeptNode >> hasFixedOrder [

	^ input hasFixedOrder
]

{ #category : 'initialization' }
DsKeptNode >> keep: aKept partitions: anInteger [
	"When nobody holds me any more, nothing of it stays. The registry has a lock of Pharo, and all processes use it."

	kept := aKept.
	count := anInteger.
	DsUndisturbed value: [ self finalizationRegistry add: self finalizer: aKept ]
]

{ #category : 'accessing' }
DsKeptNode >> kept [

	^ kept
]

{ #category : 'accessing' }
DsKeptNode >> label [

	^ 'kept: ' , kept label
]

{ #category : 'accessing' }
DsKeptNode >> partitionCount [

	^ count
]

{ #category : 'plan' }
DsKeptNode >> positionsAndPiecesIn: aJob [
	"All is kept, so there is no piece to read. A position is the number of a partition."

	^ kept indexes collect: [ :each | each -> nil ]
]

{ #category : 'plan' }
DsKeptNode >> reader [

	^ DsReader new
]

{ #category : 'initialization' }
DsKeptNode >> setInput: aNode kept: aKept [

	input := aNode.
	self keep: aKept partitions: aNode partitionCount
]
