"
I replace each element by what the block answers for it.

	pool := DsPool workers: 2.
	((pool partition: (1 to: 10)) collect: [ :each | each squared ]) asArray
"
Class {
	#name : 'DsCollectStep',
	#superclass : 'DsStep',
	#category : 'Distributed-Steps',
	#package : 'Distributed',
	#tag : 'Steps'
}

{ #category : 'operations' }
DsCollectStep >> into: aBlock in: aRun [

	| function |
	function := block.
	^ [ :each | aBlock value: (function value: each) ]
]

{ #category : 'testing' }
DsCollectStep >> keepsPlaces [

	^ true
]
