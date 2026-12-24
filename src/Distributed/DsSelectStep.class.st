"
I keep the elements for which the block answers what is wanted: true for #select:, false for #reject:.

	pool := DsPool workers: 2.
	((pool partition: (1 to: 10)) select: [ :each | each even ]) asArray
"
Class {
	#name : 'DsSelectStep',
	#superclass : 'DsStep',
	#instVars : [
		'wanted'
	],
	#category : 'Distributed-Steps',
	#package : 'Distributed',
	#tag : 'Steps'
}

{ #category : 'operations' }
DsSelectStep >> into: aBlock in: aRun [

	| function answer |
	function := block.
	answer := wanted.
	^ [ :each | (function value: each) == answer ifTrue: [ aBlock value: each ] ]
]

{ #category : 'testing' }
DsSelectStep >> keepsKeys [

	^ true
]

{ #category : 'testing' }
DsSelectStep >> keepsPlaces [

	^ true
]

{ #category : 'accessing' }
DsSelectStep >> wanted: aBoolean [

	wanted := aBoolean
]
