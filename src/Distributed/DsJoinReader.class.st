"
I read one partition of two collections of pairs, cut by the same hash of the key, and give key -> { left. right } for each pair of a left and a right value of the same key. A side that is kept gives its pairs without a match too, with nil at the place of the other value.

The right side is in a dictionary and the left side passes by it. When the right side is too large for the memory, both sides are written to files, cut in smaller partitions by another hash, and each is joined alone.
"
Class {
	#name : 'DsJoinReader',
	#superclass : 'DsReader',
	#instVars : [
		'keepsLeft',
		'keepsRight'
	],
	#category : 'Distributed-Exchange',
	#package : 'Distributed',
	#tag : 'Exchange'
}

{ #category : 'instance creation' }
DsJoinReader class >> keepsLeft: aBoolean keepsRight: anotherBoolean [

	^ self new
		  setKeepsLeft: aBoolean keepsRight: anotherBoolean;
		  yourself
]

{ #category : 'private' }
DsJoinReader >> cut: leftParts like: aWriter level: aLevel in: aRun into: aBlock [
	"The right side did not fit in the memory and is in smaller partitions. Cut the left side by the same hash, and join each partition alone."

	| writer |
	aWriter close.
	writer := self writerIn: aRun level: aLevel.
	aRun chunksOf: leftParts do: [ :records | records do: [ :each | writer add: each ] ].
	writer close.
	1 to: writer partitionCount do: [ :index |
			self
				read: (writer partsAt: index)
				with: (aWriter partsAt: index)
				level: aLevel + 1
				in: aRun
				into: aBlock ]
]

{ #category : 'private' }
DsJoinReader >> passLeft: parts by: values in: aRun into: aBlock [

	| matched |
	matched := Set new.
	aRun chunksOf: parts do: [ :records |
			records do: [ :each |
					| others |
					others := values at: each key ifAbsent: [ nil ].
					others
						ifNil: [
								keepsLeft ifTrue: [
										aBlock value: each key -> {
												each value.
												nil } ] ]
						ifNotNil: [
								keepsRight ifTrue: [ matched add: each key ].
								others do: [ :other |
										aBlock value: each key -> {
												each value.
												other } ] ] ] ].
	keepsRight ifFalse: [ ^ self ].
	values keysAndValuesDo: [ :key :others |
			(matched includes: key) ifFalse: [
					others do: [ :other |
							aBlock value: key -> {
									nil.
									other } ] ] ]
]

{ #category : 'operations' }
DsJoinReader >> read: aPiece in: aRun into: aBlock [

	self
		read: aPiece parts
		with: aPiece others
		level: 1
		in: aRun
		into: aBlock
]

{ #category : 'private' }
DsJoinReader >> read: leftParts with: rightParts level: aLevel in: aRun into: aBlock [

	| values writer |
	values := Dictionary new.
	aRun chunksOf: rightParts do: [ :records |
			writer ifNotNil: [ records do: [ :each | writer add: each ] ] ifNil: [
					records do: [ :each | (values at: each key ifAbsentPut: [ OrderedCollection new ]) addLast: each value ].
					(values size > 1 and: [ aLevel < self deepestLevel and: [ aRun isMemoryShort ] ]) ifTrue: [
							writer := self writerIn: aRun level: aLevel.
							values keysAndValuesDo: [ :key :all | all do: [ :each | writer add: key -> each ] ].
							values := nil ] ] ].
	writer
		ifNil: [
				self
					passLeft: leftParts
					by: values
					in: aRun
					into: aBlock ]
		ifNotNil: [
				self
					cut: leftParts
					like: writer
					level: aLevel
					in: aRun
					into: aBlock ]
]

{ #category : 'initialization' }
DsJoinReader >> setKeepsLeft: aBoolean keepsRight: anotherBoolean [

	keepsLeft := aBoolean.
	keepsRight := anotherBoolean
]

{ #category : 'private' }
DsJoinReader >> writerIn: aRun level: aLevel [

	^ DsHashWriter in: aRun partitions: self smallerPartitions level: aLevel
]
