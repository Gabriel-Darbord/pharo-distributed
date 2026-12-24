"
I am the beginning of a plan that reads what #saved wrote. There is no node before me: my elements cannot be computed again, and need not be.
"
Class {
	#name : 'DsSavedNode',
	#superclass : 'DsKeptNode',
	#instVars : [
		'cut'
	],
	#category : 'Distributed-Plan',
	#package : 'Distributed',
	#tag : 'Plan'
}

{ #category : 'instance creation' }
DsSavedNode class >> saved: aSaved cut: aCutOrNil [

	^ self new
		  setSaved: aSaved cut: aCutOrNil;
		  yourself
]

{ #category : 'plan' }
DsSavedNode >> branchesIgnoringKept: aBoolean [

	kept isComplete ifFalse: [ kept signalGone ].
	^ { ((DsBranch leaf: self) keeping: (DsKeepPoint kept: kept offset: 0 stepIndex: 0)) }
]

{ #category : 'partitions' }
DsSavedNode >> cut [
	"How my pairs were cut when they were saved. New code may put a key in another partition: see #hasCurrentCut."

	^ cut
]

{ #category : 'partitions' }
DsSavedNode >> hasCurrentCut [

	^ cut isNil or: [ kept isOfCurrentCode ]
]

{ #category : 'partitions' }
DsSavedNode >> hasFixedOrder [

	^ true
]

{ #category : 'accessing' }
DsSavedNode >> label [

	^ 'saved: ' , kept label
]

{ #category : 'initialization' }
DsSavedNode >> setSaved: aSaved cut: aCutOrNil [

	self keep: aSaved partitions: aSaved indexes size.
	cut := aCutOrNil
]
