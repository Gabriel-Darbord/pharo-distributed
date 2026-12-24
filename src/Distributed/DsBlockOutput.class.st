"
I write each element to the partition whose number a block of the user answers, modulo the count of partitions. The block gets the key of a pair, or the element.

	DsBlockOutput partitions: 8 function: aFunction usesKey: true
"
Class {
	#name : 'DsBlockOutput',
	#superclass : 'DsHashOutput',
	#instVars : [
		'function',
		'usesKey'
	],
	#category : 'Distributed-Exchange',
	#package : 'Distributed',
	#tag : 'Exchange'
}

{ #category : 'instance creation' }
DsBlockOutput class >> partitions: anInteger function: aFunction usesKey: aBoolean [

	^ (self partitions: anInteger combiner: nil)
		  setFunction: aFunction usesKey: aBoolean;
		  yourself
]

{ #category : 'accessing' }
DsBlockOutput >> label [

	^ 'write by {1}{2} in {3} partitions' format: {
			  function distributedLabel.
			  (usesKey
				   ifTrue: [ ' of the key' ]
				   ifFalse: [ '' ]).
			  partitionCount }
]

{ #category : 'operations' }
DsBlockOutput >> newWriterIn: aRun [

	^ (DsBlockWriter in: aRun partitions: partitionCount)
		  setFunction: function usesKey: usesKey;
		  yourself
]

{ #category : 'initialization' }
DsBlockOutput >> setFunction: aFunction usesKey: aBoolean [

	function := aFunction.
	usesKey := aBoolean
]
