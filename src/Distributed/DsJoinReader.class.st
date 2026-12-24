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
DsJoinReader >> cut: left like: aWriter level: aLevel in: aRun into: aBlock [
	"The right side did not fit in the memory and is in smaller partitions. Cut the left side by the same hash, and join each partition alone."

	| writer |
	aWriter close.
	writer := self writerIn: aRun level: aLevel.
	left do: [ :each | writer add: each ] in: aRun.
	writer close.
	1 to: writer partitionCount do: [ :index |
			self
				join: (DsPartsFeed parts: (writer partsAt: index))
				with: (DsPartsFeed parts: (aWriter partsAt: index))
				level: aLevel + 1
				in: aRun
				into: aBlock ]
]

{ #category : 'private' }
DsJoinReader >> is: values tooLargeAt: aLevel in: aRun [
	"One key cannot be cut."

	^ values size > 1 and: [ aLevel < self deepestLevel and: [ aRun isMemoryShort ] ]
]

{ #category : 'operations' }
DsJoinReader >> join: left with: right level: aLevel in: aRun into: aBlock [
	"The two sides are feeds: they understand #do:in:."

	| values writer count |
	values := DsKeyTable new.
	writer := nil.
	count := 0.
	right
		do: [ :each |
				writer ifNotNil: [ writer add: each ] ifNil: [
						(values pairAt: each key)
							ifNil: [ values addMissing: each key -> (OrderedCollection with: each value) ]
							ifNotNil: [ :known | known value addLast: each value ].
						count := count + 1.
						((count bitAnd: 255) = 0 and: [ self is: values tooLargeAt: aLevel in: aRun ]) ifTrue: [
								writer := self writerOf: values in: aRun level: aLevel.
								values := nil ] ] ]
		in: aRun.
	writer
		ifNil: [
				self
					passLeft: left
					by: values
					in: aRun
					into: aBlock ]
		ifNotNil: [
				self
					cut: left
					like: writer
					level: aLevel
					in: aRun
					into: aBlock ]
]

{ #category : 'private' }
DsJoinReader >> passLeft: left by: values in: aRun into: aBlock [

	| matched |
	matched := Set new.
	left
		do: [ :each |
				(values pairAt: each key)
					ifNil: [
							keepsLeft ifTrue: [
									aBlock value: each key -> {
											each value.
											nil } ] ]
					ifNotNil: [ :others |
							keepsRight ifTrue: [ matched add: each key ].
							others value do: [ :other |
									aBlock value: each key -> {
											each value.
											other } ] ] ]
		in: aRun.
	keepsRight ifFalse: [ ^ self ].
	values do: [ :others |
			(matched includes: others key) ifFalse: [
					others value do: [ :other |
							aBlock value: others key -> {
									nil.
									other } ] ] ]
]

{ #category : 'operations' }
DsJoinReader >> read: aPiece in: aRun into: aBlock [

	self
		join: (DsPartsFeed parts: aPiece parts)
		with: (DsPartsFeed parts: aPiece others)
		level: 1
		in: aRun
		into: aBlock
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

{ #category : 'private' }
DsJoinReader >> writerOf: values in: aRun level: aLevel [
	"Write what was read up to now, and answer what writes the rest."

	| writer |
	writer := self writerIn: aRun level: aLevel.
	values do: [ :all | all value do: [ :each | writer add: all key -> each ] ].
	^ writer
]
