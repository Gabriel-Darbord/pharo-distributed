"
I put the partitions of several nodes one after the other.
"
Class {
	#name : 'DsUnion',
	#superclass : 'DsNode',
	#instVars : [
		'inputs'
	],
	#category : 'Distributed-Plan',
	#package : 'Distributed',
	#tag : 'Plan'
}

{ #category : 'instance creation' }
DsUnion class >> of: nodes [

	^ self new
		  label: ',';
		  setInputs: nodes;
		  yourself
]

{ #category : 'plan' }
DsUnion >> branchesIgnoringKept: aBoolean [

	^ inputs flatCollect: [ :each | each branchesIgnoringKept: aBoolean ]
]

{ #category : 'partitions' }
DsUnion >> hasFixedOrder [

	^ inputs allSatisfy: [ :each | each hasFixedOrder ]
]

{ #category : 'accessing' }
DsUnion >> partitionCount [

	^ inputs inject: 0 into: [ :sum :each | sum + each partitionCount ]
]

{ #category : 'initialization' }
DsUnion >> setInputs: nodes [

	inputs := nodes
]
