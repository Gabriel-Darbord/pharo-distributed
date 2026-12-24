"
I choose the partition by the hash of the whole element. See DsSpreadOutput.
"
Class {
	#name : 'DsElementWriter',
	#superclass : 'DsHashWriter',
	#category : 'Distributed-Exchange',
	#package : 'Distributed',
	#tag : 'Exchange'
}

{ #category : 'private' }
DsElementWriter >> partitionOf: anObject [

	^ self indexOf: anObject
]
