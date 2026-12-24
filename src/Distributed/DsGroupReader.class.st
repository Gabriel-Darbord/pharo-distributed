"
I read one partition of an exchange by key and give each key once, with the value that my combiner makes: key -> value.

The states are in a dictionary. When it grows too large for the memory, I write it to a file, cut in smaller partitions by another hash of the key, and so all that comes after it. Each of these is then read as I read mine. Only the states of one key must fit in the memory together.
"
Class {
	#name : 'DsGroupReader',
	#superclass : 'DsReader',
	#instVars : [
		'combiner'
	],
	#category : 'Distributed-Exchange',
	#package : 'Distributed',
	#tag : 'Exchange'
}

{ #category : 'instance creation' }
DsGroupReader class >> combiner: aCombiner [

	^ self new
		  setCombiner: aCombiner;
		  yourself
]

{ #category : 'operations' }
DsGroupReader >> read: aPiece in: aRun into: aBlock [

	self
		read: aPiece parts
		level: 1
		in: aRun
		into: aBlock
]

{ #category : 'private' }
DsGroupReader >> read: parts level: aLevel in: aRun into: aBlock [

	| states writer |
	states := DsStates combiner: combiner.
	aRun chunksOf: parts do: [ :records |
			combiner sendsStates
				ifTrue: [ states mergeAll: records ]
				ifFalse: [ states addAll: records ].
			(states size > 1 and: [ aLevel < self deepestLevel and: [ aRun isMemoryShort ] ]) ifTrue: [
					writer ifNil: [ writer := DsHashWriter in: aRun partitions: self smallerPartitions level: aLevel ].
					states writeTo: writer ] ].
	writer ifNil: [ ^ states do: aBlock ].
	states writeTo: writer.
	states := nil.
	self
		readAllOf: writer
		level: aLevel + 1
		in: aRun
		into: aBlock
]

{ #category : 'operations' }
DsGroupReader >> readAllOf: aWriter level: aLevel in: aRun into: aBlock [
	"The writer has what did not fit in the memory, in partitions so small that each does."

	aWriter close.
	1 to: aWriter partitionCount do: [ :index |
			self
				read: (aWriter partsAt: index)
				level: aLevel
				in: aRun
				into: aBlock ]
]

{ #category : 'initialization' }
DsGroupReader >> setCombiner: aCombiner [

	combiner := aCombiner
]
