"
I am the output of the tasks that cut their pairs by the hash of the key, for an exchange. With a combiner, the pairs of one key become one before they are written.
"
Class {
	#name : 'DsHashOutput',
	#superclass : 'DsOutput',
	#instVars : [
		'partitionCount',
		'combiner'
	],
	#category : 'Distributed-Exchange',
	#package : 'Distributed',
	#tag : 'Exchange'
}

{ #category : 'instance creation' }
DsHashOutput class >> partitions: anInteger combiner: aCombinerOrNil [

	^ self new
		  setPartitionCount: anInteger combiner: aCombinerOrNil;
		  yourself
]

{ #category : 'accessing' }
DsHashOutput >> combiner [

	^ combiner
]

{ #category : 'testing' }
DsHashOutput >> combines [
	"Whether the pairs of one key become one before the exchange."

	^ combiner isNotNil and: [ combiner sendsStates ]
]

{ #category : 'accessing' }
DsHashOutput >> label [

	^ '{1}write by hash of the key in {2} partitions' format: {
			  (self combines
				   ifTrue: [ 'combine, ' ]
				   ifFalse: [ '' ]).
			  partitionCount }
]

{ #category : 'operations' }
DsHashOutput >> newWriterIn: aRun [

	^ DsHashWriter in: aRun partitions: partitionCount
]

{ #category : 'accessing' }
DsHashOutput >> partitionCount [

	^ partitionCount
]

{ #category : 'initialization' }
DsHashOutput >> setPartitionCount: anInteger combiner: aCombinerOrNil [

	partitionCount := anInteger.
	combiner := aCombinerOrNil
]

{ #category : 'accessing' }
DsHashOutput >> targetClass [

	^ self combines
		  ifTrue: [ DsCombineTarget ]
		  ifFalse: [ DsHashTarget ]
]
