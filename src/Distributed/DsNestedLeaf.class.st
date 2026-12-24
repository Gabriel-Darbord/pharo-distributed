"
I am the beginning of a branch whose partitions are each made of several of other branches. One task reads the pieces of all of them, with the steps they have.

My groups say which: an array of numbers for each of my partitions. The partitions of the first branch have the numbers from 1 on, those of the second one come after them.
"
Class {
	#name : 'DsNestedLeaf',
	#superclass : 'DsNode',
	#instVars : [
		'branches',
		'groups',
		'reader'
	],
	#category : 'Distributed-Plan',
	#package : 'Distributed',
	#tag : 'Plan'
}

{ #category : 'instance creation' }
DsNestedLeaf class >> label: aString branches: branches groups: groups reader: aReader [

	^ self new
		  label: aString;
		  setBranches: branches groups: groups reader: aReader;
		  yourself
]

{ #category : 'plan' }
DsNestedLeaf >> exchanges [

	^ branches flatCollect: [ :each | each exchanges ]
]

{ #category : 'plan' }
DsNestedLeaf >> nestedBranches [

	^ branches
]

{ #category : 'accessing' }
DsNestedLeaf >> partitionCount [

	^ groups size
]

{ #category : 'plan' }
DsNestedLeaf >> piecesIn: aJob [
	"A sort may have fewer partitions than it said: their numbers are missing."

	| found |
	found := self stagePiecesIn: aJob.
	^ groups collect: [ :group |
		  DsNestedPiece pieces: (group select: [ :each | found includesKey: each ] thenCollect: [ :each | found at: each ]) ]
]

{ #category : 'accessing' }
DsNestedLeaf >> reader [

	^ reader
]

{ #category : 'initialization' }
DsNestedLeaf >> setBranches: anArray groups: aCollection reader: aReader [

	branches := anArray.
	groups := aCollection.
	reader := aReader
]

{ #category : 'private' }
DsNestedLeaf >> stagePiecesIn: aJob [
	"Answer the pieces of all the branches by their number."

	| found offset |
	found := Dictionary new.
	offset := 0.
	branches doWithIndex: [ :branch :branchNumber |
			(branch positionsAndPiecesIn: aJob) do: [ :each |
					found at: offset + each key put: (DsStagePiece
							 branch: branch
							 number: branchNumber
							 position: each key
							 piece: each value) ].
			offset := offset + branch partitionCount ].
	^ found
]
