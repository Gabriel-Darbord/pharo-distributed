"
I apply a DsStep to the elements of the node before me. Each partition does it alone.
"
Class {
	#name : 'DsStepNode',
	#superclass : 'DsNode',
	#instVars : [
		'input',
		'step'
	],
	#category : 'Distributed-Plan',
	#package : 'Distributed',
	#tag : 'Plan'
}

{ #category : 'instance creation' }
DsStepNode class >> input: aNode step: aStep [

	^ self new
		  setInput: aNode step: aStep;
		  yourself
]

{ #category : 'plan' }
DsStepNode >> branchesIgnoringKept: aBoolean [

	step needsCut ifTrue: [ input := input withCurrentCut ].
	^ (input branchesIgnoringKept: aBoolean) collect: [ :each | each with: step ]
]

{ #category : 'partitions' }
DsStepNode >> cut [

	^ step keepsKeys ifTrue: [ input cut ]
]

{ #category : 'partitions' }
DsStepNode >> hasCurrentCut [

	^ step needsCut or: [ input hasCurrentCut ]
]

{ #category : 'partitions' }
DsStepNode >> hasFixedOrder [

	^ step keepsPlaces and: [ input hasFixedOrder ]
]

{ #category : 'accessing' }
DsStepNode >> label [

	^ step label
]

{ #category : 'accessing' }
DsStepNode >> partitionCount [

	^ input partitionCount
]

{ #category : 'initialization' }
DsStepNode >> setInput: aNode step: aStep [

	input := aNode.
	step := aStep
]
