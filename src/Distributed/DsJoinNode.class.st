"
I join two collections that are cut in the same way. Partition n of one side has all the pairs that the pairs in partition n of the other side can match, so one task reads both and nothing moves.

A side that is cut in another way was put through an exchange first: then only this one moves.
"
Class {
	#name : 'DsJoinNode',
	#superclass : 'DsNode',
	#instVars : [
		'left',
		'right',
		'reader'
	],
	#category : 'Distributed-Plan',
	#package : 'Distributed',
	#tag : 'Plan'
}

{ #category : 'instance creation' }
DsJoinNode class >> label: aString left: aNode right: anotherNode reader: aReader [
	"Both nodes have the same cut."

	^ self new
		  label: aString;
		  setLeft: aNode right: anotherNode reader: aReader;
		  yourself
]

{ #category : 'plan' }
DsJoinNode >> branchesIgnoringKept: aBoolean [
	"What is cut has one branch: that of the exchange that cut it, or of what was kept after it."

	| branches |
	left := left withCurrentCut.
	right := right withCurrentCut.
	branches := (left branchesIgnoringKept: aBoolean) , (right branchesIgnoringKept: aBoolean).
	^ { (DsBranch leaf: (DsNestedLeaf
			    label: self label , ' with partitions that are cut in the same way'
			    branches: branches
			    groups: ((1 to: self partitionCount) collect: [ :index |
						     {
							     index.
							     (index + self partitionCount) } ])
			    reader: (DsAlignedJoinReader branches: branches joiner: reader))) }
]

{ #category : 'partitions' }
DsJoinNode >> cut [

	^ left cut
]

{ #category : 'accessing' }
DsJoinNode >> partitionCount [

	^ left partitionCount
]

{ #category : 'initialization' }
DsJoinNode >> setLeft: aNode right: anotherNode reader: aReader [

	left := aNode.
	right := anotherNode.
	reader := aReader
]
