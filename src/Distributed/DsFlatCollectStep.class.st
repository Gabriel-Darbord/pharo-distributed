"
I replace each element by all the elements of the collection that the block answers for it.

	pool := DsPool workers: 2.
	((pool partition: #( 'to be' 'or not' )) flatCollect: [ :each | each substrings ]) asArray
"
Class {
	#name : 'DsFlatCollectStep',
	#superclass : 'DsStep',
	#category : 'Distributed-Steps',
	#package : 'Distributed',
	#tag : 'Steps'
}

{ #category : 'operations' }
DsFlatCollectStep >> into: aBlock in: aRun [

	| function |
	function := block.
	^ [ :each | (function value: each) do: aBlock ]
]
