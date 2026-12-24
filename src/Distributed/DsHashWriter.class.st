"
I cut pairs in partitions by the hash of their key and write them to one file. Each partition has a buffer of records, which goes to the file as a chunk when it is full, or when the memory is short.

The level chooses the hash function, so that a partition that is too large can be cut again by another one.
"
Class {
	#name : 'DsHashWriter',
	#superclass : 'Object',
	#instVars : [
		'run',
		'chunks',
		'buffers',
		'counts',
		'partitionCount',
		'level',
		'extents',
		'rows'
	],
	#category : 'Distributed-Exchange',
	#package : 'Distributed',
	#tag : 'Exchange'
}

{ #category : 'instance creation' }
DsHashWriter class >> in: aRun partitions: anInteger [

	^ self in: aRun partitions: anInteger level: 0
]

{ #category : 'instance creation' }
DsHashWriter class >> in: aRun partitions: anInteger level: aLevel [
	"A level above 0 is for a partition that did not fit in the memory of the task that read it."

	^ self new
		  setRun: aRun partitions: anInteger level: aLevel;
		  yourself
]

{ #category : 'adding' }
DsHashWriter >> add: anObject [

	| index buffer count |
	index := self partitionOf: anObject.
	buffer := buffers at: index.
	count := (counts at: index) + 1.
	buffer at: count put: anObject.
	counts at: index put: count.
	count = buffer size ifTrue: [ self flush: index ].
	rows := rows + 1.
	(rows bitAnd: 1023) = 0 ifTrue: [ run isMemoryShort ifTrue: [ self flush ] ]
]

{ #category : 'operations' }
DsHashWriter >> close [
	"Write what is left. Afterwards #partsAt: answers what was written."

	self flush.
	chunks close
]

{ #category : 'operations' }
DsHashWriter >> flush [

	1 to: partitionCount do: [ :index | self flush: index ]
]

{ #category : 'operations' }
DsHashWriter >> flush: index [

	| count |
	count := counts at: index.
	count = 0 ifTrue: [ ^ self ].
	(extents at: index) add: (chunks write: ((buffers at: index) copyFrom: 1 to: count)).
	counts at: index put: 0.
	buffers at: index put: (Array new: chunks chunkSize)
]

{ #category : 'private' }
DsHashWriter >> indexOf: aKey [
	"The hash is mixed before the partition is taken from its high bits: small integers follow each other, and each level must cut otherwise than the one before."

	| hash |
	partitionCount = 1 ifTrue: [ ^ 1 ].
	hash := ((aKey distributedHash bitAnd: 16r3FFFFFFF) + (level * 40503)) hashMultiply.
	hash := (hash bitXor: (hash bitShift: -15)) hashMultiply.
	^ (hash * partitionCount bitShift: -28) + 1
]

{ #category : 'operations' }
DsHashWriter >> keepFile [

	chunks file ifNotNil: [ :file | run keep: file ]
]

{ #category : 'accessing' }
DsHashWriter >> partitionCount [

	^ partitionCount
]

{ #category : 'private' }
DsHashWriter >> partitionOf: aPair [

	^ self indexOf: aPair key
]

{ #category : 'accessing' }
DsHashWriter >> partsAt: anInteger [

	^ self stored partsAt: anInteger
]

{ #category : 'accessing' }
DsHashWriter >> rows [

	^ rows
]

{ #category : 'initialization' }
DsHashWriter >> setRun: aRun partitions: anInteger level: aLevel [

	run := aRun.
	partitionCount := anInteger.
	level := aLevel.
	rows := 0.
	chunks := (DsChunkWriter in: aRun)
		          isSpill: aLevel > 0;
		          yourself.
	buffers := (1 to: anInteger) collect: [ :each | Array new: 256 ].
	counts := Array new: anInteger withAll: 0.
	extents := (1 to: anInteger) collect: [ :each | OrderedCollection new ]
]

{ #category : 'accessing' }
DsHashWriter >> stored [

	^ DsStored
		  storage: run storage
		  path: (chunks file ifNotNil: [ :file | file fullName ])
		  partitions: (extents collect: [ :each | each asArray ])
]
