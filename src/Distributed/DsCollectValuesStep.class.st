"
I change the values of pairs. The keys stay, so the pairs stay in the partition where the key belongs.
"
Class {
	#name : 'DsCollectValuesStep',
	#superclass : 'DsCollectStep',
	#category : 'Distributed-Steps',
	#package : 'Distributed',
	#tag : 'Steps'
}

{ #category : 'operations' }
DsCollectValuesStep >> into: aBlock in: aRun [

	| function |
	function := block.
	^ [ :each | aBlock value: each key -> (function value: each value) ]
]

{ #category : 'testing' }
DsCollectValuesStep >> keepsKeys [

	^ true
]
