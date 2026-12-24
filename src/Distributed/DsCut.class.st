"
I say how the pairs of a collection are spread over its partitions: by the hash of the key. All the pairs of one key are in one partition. Two collections whose cuts are equal have each key in partitions with the same number, so a join of them moves nothing.

	(DsCut partitions: 8) = (DsCut partitions: 8)
"
Class {
	#name : 'DsCut',
	#superclass : 'Object',
	#instVars : [
		'count'
	],
	#category : 'Distributed-Exchange',
	#package : 'Distributed',
	#tag : 'Exchange'
}

{ #category : 'instance creation' }
DsCut class >> partitions: anInteger [

	^ self new
		  setPartitionCount: anInteger;
		  yourself
]

{ #category : 'comparing' }
DsCut >> = anObject [

	^ self class = anObject class and: [ count = anObject partitionCount ]
]

{ #category : 'comparing' }
DsCut >> hash [

	^ count hash
]

{ #category : 'accessing' }
DsCut >> label [

	^ 'by key'
]

{ #category : 'accessing' }
DsCut >> output [
	"Answer what writes the partitions."

	^ DsHashOutput partitions: count combiner: nil
]

{ #category : 'accessing' }
DsCut >> partitionCount [

	^ count
]

{ #category : 'initialization' }
DsCut >> setPartitionCount: anInteger [

	count := anInteger
]
