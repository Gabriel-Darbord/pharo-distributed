"
I spread elements evenly, for who only wants another number of partitions.

A task may run again when a worker was lost, and each element must then go where it went before. When the elements come in an order that is always the same, their place in it says the partition. After an exchange the order depends on the memory that the tasks had, so the hash of the element decides, which is that of the key for a pair.

	DsSpreadOutput partitions: 8 hasFixedOrder: true
"
Class {
	#name : 'DsSpreadOutput',
	#superclass : 'DsHashOutput',
	#instVars : [
		'hasFixedOrder'
	],
	#category : 'Distributed-Exchange',
	#package : 'Distributed',
	#tag : 'Exchange'
}

{ #category : 'instance creation' }
DsSpreadOutput class >> partitions: anInteger hasFixedOrder: aBoolean [

	^ (self partitions: anInteger combiner: nil)
		  hasFixedOrder: aBoolean;
		  yourself
]

{ #category : 'initialization' }
DsSpreadOutput >> hasFixedOrder: aBoolean [

	hasFixedOrder := aBoolean
]

{ #category : 'accessing' }
DsSpreadOutput >> label [

	^ 'spread over {1} partitions' format: { partitionCount }
]

{ #category : 'operations' }
DsSpreadOutput >> newWriterIn: aRun [

	^ (hasFixedOrder
		   ifTrue: [ DsSpreadWriter ]
		   ifFalse: [ DsElementWriter ]) in: aRun partitions: partitionCount
]
