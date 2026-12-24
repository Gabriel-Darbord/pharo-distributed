"
I make fewer partitions of a collection: each of mine is some of those before it, one after the other. Nothing moves.
"
Class {
	#name : 'DsGatherNode',
	#superclass : 'DsNode',
	#instVars : [
		'input',
		'count'
	],
	#category : 'Distributed-Plan',
	#package : 'Distributed',
	#tag : 'Plan'
}

{ #category : 'instance creation' }
DsGatherNode class >> input: aNode partitions: anInteger [
	"Not more than the node has."

	^ self new
		  setInput: aNode partitions: anInteger;
		  yourself
]

{ #category : 'plan' }
DsGatherNode >> branchesIgnoringKept: aBoolean [

	| branches size |
	branches := input branchesIgnoringKept: aBoolean.
	size := input partitionCount.
	^ { (DsBranch leaf: (DsNestedLeaf
			    label: self label
			    branches: branches
			    groups: ((1 to: count) collect: [ :index | index - 1 * size // count + 1 to: index * size // count ])
			    reader: (DsNestedReader branches: branches))) }
]

{ #category : 'partitions' }
DsGatherNode >> hasFixedOrder [

	^ input hasFixedOrder
]

{ #category : 'accessing' }
DsGatherNode >> label [

	^ '{1} partitions put together in {2}' format: {
			  input partitionCount.
			  count }
]

{ #category : 'accessing' }
DsGatherNode >> partitionCount [

	^ count
]

{ #category : 'initialization' }
DsGatherNode >> setInput: aNode partitions: anInteger [

	input := aNode.
	count := anInteger
]
