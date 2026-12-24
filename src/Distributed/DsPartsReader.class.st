"
I give the elements of a partition as they were written, for an exchange that only moves them.
"
Class {
	#name : 'DsPartsReader',
	#superclass : 'DsReader',
	#category : 'Distributed-Exchange',
	#package : 'Distributed',
	#tag : 'Exchange'
}

{ #category : 'operations' }
DsPartsReader >> read: aPiece in: aRun into: aBlock [

	aRun chunksOf: aPiece parts do: [ :records | records do: aBlock ]
]
