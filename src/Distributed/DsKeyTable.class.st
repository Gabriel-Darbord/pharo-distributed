"
I hold associations by their key, as a Dictionary does, for the work that is done once for each record of an exchange: look for a key and add it when it is new. A Dictionary looks twice for that, and takes several times as long.

	table := DsKeyTable new.
	(table pairAt: 'a') ifNil: [ table addMissing: 'a' -> 1 ] ifNotNil: [ :pair | pair value: pair value + 1 ]

#pairAt: remembers the free place that it found, so #addMissing: must come right after it, with the same key.

I give the associations in the order in which they came, and not in that of the places. What I give often goes to another table like me: keys that come in the order of their places would all want the same few places while that one is small.
"
Class {
	#name : 'DsKeyTable',
	#superclass : 'Object',
	#instVars : [
		'places',
		'pairs',
		'size',
		'shift',
		'free'
	],
	#category : 'Distributed-Exchange',
	#package : 'Distributed',
	#tag : 'Exchange'
}

{ #category : 'adding' }
DsKeyTable >> addMissing: anAssociation [
	"#pairAt: has just answered nil for its key."

	size = pairs size ifTrue: [
			self grow.
			self pairAt: anAssociation key ].
	size := size + 1.
	pairs at: size put: anAssociation.
	places at: free put: anAssociation
]

{ #category : 'private' }
DsKeyTable >> allocate: bits [
	"There is a place for each number of that many bits, and two for each pair."

	places := Array new: (1 bitShift: bits).
	shift := bits - 28
]

{ #category : 'enumerating' }
DsKeyTable >> do: aBlock [
	"Give the associations in the order in which they were added."

	1 to: size do: [ :index | aBlock value: (pairs at: index) ]
]

{ #category : 'private' }
DsKeyTable >> grow [

	| last |
	pairs := (Array new: size * 2)
		         replaceFrom: 1
		         to: size
		         with: pairs
		         startingAt: 1;
		         yourself.
	self allocate: shift + 29.
	last := places size - 1.
	1 to: size do: [ :each |
			| pair hash index |
			pair := pairs at: each.
			hash := pair key hash.
			index := ((hash bitXor: (hash bitShift: -20)) bitAnd: 16rFFFFFFF) hashMultiply bitShift: shift.
			[ (places at: index + 1) == nil ] whileFalse: [ index := index + 1 bitAnd: last ].
			places at: index + 1 put: pair ]
]

{ #category : 'initialization' }
DsKeyTable >> initialize [

	super initialize.
	size := 0.
	pairs := Array new: 32.
	self allocate: 6
]

{ #category : 'accessing' }
DsKeyTable >> pairAt: aKey [
	"Answer the association with the key, or nil. All the bits of the hash count: the high ones are mixed with the low ones, and the high bits of the product, which choose the place, depend on all of these.
	This runs once or twice for each record of an exchange: == is compiled in place, and #isNil would make it half as fast again."

	| hash index pair last |
	hash := aKey hash.
	last := places size - 1.
	index := ((hash bitXor: (hash bitShift: -20)) bitAnd: 16rFFFFFFF) hashMultiply bitShift: shift.
	[ (pair := places at: index + 1) == nil ] whileFalse: [
			pair key = aKey ifTrue: [ ^ pair ].
			index := index + 1 bitAnd: last ].
	free := index + 1.
	^ nil
]

{ #category : 'accessing' }
DsKeyTable >> size [

	^ size
]
