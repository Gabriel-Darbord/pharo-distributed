"
I write to the partitions that a block of the user chooses. See DsBlockOutput.
"
Class {
	#name : 'DsBlockWriter',
	#superclass : 'DsHashWriter',
	#instVars : [
		'function',
		'usesKey'
	],
	#category : 'Distributed-Exchange',
	#package : 'Distributed',
	#tag : 'Exchange'
}

{ #category : 'private' }
DsBlockWriter >> partitionOf: anObject [

	| number |
	number := function value: (usesKey
			           ifTrue: [ anObject key ]
			           ifFalse: [ anObject ]).
	number isInteger ifFalse: [
		DsError signal: 'The block that chooses a partition must answer an integer, and not ' , number printString ].
	^ number \\ partitionCount + 1
]

{ #category : 'initialization' }
DsBlockWriter >> setFunction: aFunction usesKey: aBoolean [

	function := aFunction.
	usesKey := aBoolean
]
