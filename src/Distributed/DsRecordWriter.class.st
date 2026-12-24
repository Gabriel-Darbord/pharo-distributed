"
I turn an array of records into bytes, many times faster than Fuel when the records are simple.

	bytes := DsRecordWriter bytesOf: { 'one' -> 1. 'two' -> 2 }.
	DsRecordReader recordsFrom: bytes

I write by columns. When all the elements of an array are integers, strings, floats, dates, booleans, pairs or arrays, I write what they hold one after the other, without the class of each. Pairs and arrays of one size are columns of columns, so a table row by row is written column by column. Fuel writes every other array, or every other column.

Two elements that are the same object may come back as two equal ones, except strings that follow each other. An array that is nested deeper than #deepest goes to Fuel, which knows how to write cycles.

The first byte of a column says what follows. DsRecordReader reads them all.
"
Class {
	#name : 'DsRecordWriter',
	#superclass : 'Object',
	#instVars : [
		'bytes',
		'size',
		'serialize'
	],
	#classVars : [
		'Kinds'
	],
	#category : 'Distributed-Sending',
	#package : 'Distributed',
	#tag : 'Sending'
}

{ #category : 'converting' }
DsRecordWriter class >> bytesOf: anArray [

	^ self bytesOf: anArray serializedWith: [ :objects | FLSerializer serializeToByteArray: objects ]
]

{ #category : 'converting' }
DsRecordWriter class >> bytesOf: anArray serializedWith: aBlock [
	"The block answers the bytes of an array whose elements I do not know."

	^ self new
		  serializeWith: aBlock;
		  writeColumn: anArray depth: 1;
		  contents
]

{ #category : 'accessing' }
DsRecordWriter class >> deepest [
	"How deep pairs and arrays may hold each other and still be written by columns."

	^ 6
]

{ #category : 'private' }
DsRecordWriter class >> integerWriters [
	"At the place of a width in bytes, what writes integers of that width. The virtual machine compiles a store of a fixed width in place, which is several times as fast as one that gets the width."

	^ #( put8Bits:at: put16Bits:at: nil put32Bits:at: nil nil nil put64Bits:at: )
]

{ #category : 'private' }
DsRecordWriter class >> kinds [
	"The writer of each class of element. Subclasses are not there: they may hold more."

	^ Kinds ifNil: [
			  Kinds := IdentityDictionary newFrom: {
					           (SmallInteger -> #writeIntegers:depth:).
					           (ByteString -> #writeStrings:depth:).
					           (ByteSymbol -> #writeSymbols:depth:).
					           (SmallFloat64 -> #writeFloats:depth:).
					           (BoxedFloat64 -> #writeFloats:depth:).
					           (Association -> #writePairs:depth:).
					           (Array -> #writeArrays:depth:).
					           (Date -> #writeDates:depth:).
					           (True -> #writeBooleans:depth:).
					           (False -> #writeBooleans:depth:) } ]
]

{ #category : 'accessing' }
DsRecordWriter >> contents [

	^ bytes copyFrom: 1 to: size
]

{ #category : 'initialization' }
DsRecordWriter >> initialize [

	super initialize.
	bytes := ByteArray new: 4096.
	size := 0
]

{ #category : 'columns' }
DsRecordWriter >> kindOf: anArray [
	"Answer the selector that writes the array, or nil when its elements are not of one kind that I know. A column with some nils has the kind of the others."

	| kinds last kind hasNil |
	kinds := self class kinds.
	hasNil := false.
	last := nil.
	anArray do: [ :each |
			| class |
			class := each class.
			class == last ifFalse: [
					each ifNil: [ hasNil := true ] ifNotNil: [
							| other |
							other := kinds at: class ifAbsent: [ ^ nil ].
							(kind isNil or: [ kind == other ]) ifFalse: [ ^ nil ].
							kind := other.
							last := class ] ] ].
	kind ifNil: [ ^ #writeNils:depth: ].
	^ hasNil
		  ifTrue: [ #writeSome:depth: ]
		  ifFalse: [ kind ]
]

{ #category : 'integers' }
DsRecordWriter >> put16Bits: anArray at: start [

	| offset |
	offset := start.
	anArray do: [ :each |
			bytes int16AtOffset: offset put: each.
			offset := offset + 2 ]
]

{ #category : 'integers' }
DsRecordWriter >> put32Bits: anArray at: start [

	| offset |
	offset := start.
	anArray do: [ :each |
			bytes int32AtOffset: offset put: each.
			offset := offset + 4 ]
]

{ #category : 'integers' }
DsRecordWriter >> put64Bits: anArray at: start [

	| offset |
	offset := start.
	anArray do: [ :each |
			bytes int64AtOffset: offset put: each.
			offset := offset + 8 ]
]

{ #category : 'integers' }
DsRecordWriter >> put8Bits: anArray at: start [

	| offset |
	offset := start.
	anArray do: [ :each |
			bytes int8AtOffset: offset put: each.
			offset := offset + 1 ]
]

{ #category : 'private' }
DsRecordWriter >> reserve: count [
	"Answer the index of the first of count new bytes."

	| start |
	start := size + 1.
	size := size + count.
	size > bytes size ifTrue: [
			bytes := (ByteArray new: (size max: bytes size * 2))
				         replaceFrom: 1
				         to: start - 1
				         with: bytes
				         startingAt: 1;
				         yourself ].
	^ start
]

{ #category : 'initialization' }
DsRecordWriter >> serializeWith: aBlock [

	serialize := aBlock
]

{ #category : 'columns' }
DsRecordWriter >> writeArrays: anArray depth: depth [
	"Arrays of one size are the rows of a table. The others are lists: their sizes, and all their elements in one column."

	| width |
	width := anArray first size.
	^ (width between: 1 and: 64) & (anArray allSatisfy: [ :each | each size = width ])
		  ifTrue: [ self writeRows: anArray width: width depth: depth ]
		  ifFalse: [ self writeLists: anArray depth: depth ]
]

{ #category : 'columns' }
DsRecordWriter >> writeBooleans: anArray depth: depth [

	| at |
	self writeByte: 9.
	self writeSize: anArray size.
	at := self reserve: anArray size.
	anArray do: [ :each |
			bytes at: at put: (each
					 ifTrue: [ 1 ]
					 ifFalse: [ 0 ]).
			at := at + 1 ]
]

{ #category : 'writing' }
DsRecordWriter >> writeByte: aByte [

	| at |
	at := self reserve: 1.
	bytes at: at put: aByte
]

{ #category : 'writing' }
DsRecordWriter >> writeBytes: aByteCollection [

	| at |
	at := self reserve: aByteCollection size.
	bytes
		replaceFrom: at
		to: size
		with: aByteCollection
		startingAt: 1
]

{ #category : 'columns' }
DsRecordWriter >> writeCharactersOf: anArray [
	"First the sizes, where -1 says that the string is the one before it, then all the characters."

	| last total at sizes |
	total := 0.
	last := nil.
	sizes := anArray collect: [ :each |
			         each == last
				         ifTrue: [ -1 ]
				         ifFalse: [
						         last := each.
						         total := total + each size.
						         each size ] ].
	self writeIntegers: sizes depth: 1.
	self writeSize: total.
	at := self reserve: total.
	anArray with: sizes do: [ :each :count |
			count > 0 ifTrue: [
					bytes
						replaceFrom: at
						to: at + count - 1
						with: each
						startingAt: 1.
					at := at + count ] ]
]

{ #category : 'columns' }
DsRecordWriter >> writeColumn: anArray depth: depth [

	| kind |
	kind := depth > self class deepest ifFalse: [ self kindOf: anArray ].
	kind ifNil: [ self writeObjects: anArray ] ifNotNil: [ self perform: kind with: anArray with: depth ]
]

{ #category : 'columns' }
DsRecordWriter >> writeDates: anArray depth: depth [

	self writeByte: 8.
	self writeIntegers: (anArray collect: [ :each | each start julianDayNumber ]) depth: depth.
	self writeIntegers: (anArray collect: [ :each | each start offset asSeconds ]) depth: depth
]

{ #category : 'columns' }
DsRecordWriter >> writeFloats: anArray depth: depth [

	| at |
	self writeByte: 2.
	self writeSize: anArray size.
	at := self reserve: anArray size * 8.
	anArray do: [ :each |
			bytes doubleAt: at put: each.
			at := at + 8 ]
]

{ #category : 'columns' }
DsRecordWriter >> writeIntegers: anArray depth: depth [
	"All have the width of the largest."

	| low high width at |
	low := 0.
	high := 0.
	anArray do: [ :each |
			each < low ifTrue: [ low := each ].
			each > high ifTrue: [ high := each ] ].
	width := #( 1 2 4 8 ) detect: [ :each | (1 bitShift: each * 8 - 1) > (high max: (low + 1) negated) ].
	self writeByte: 1.
	self writeSize: anArray size.
	self writeByte: width.
	at := self reserve: anArray size * width.
	self perform: (self class integerWriters at: width) with: anArray with: at - 1
]

{ #category : 'columns' }
DsRecordWriter >> writeLists: anArray depth: depth [

	| elements at |
	self writeByte: 7.
	self writeIntegers: (anArray collect: [ :each | each size ]) depth: depth.
	elements := Array new: (anArray inject: 0 into: [ :sum :each | sum + each size ]).
	at := 1.
	anArray do: [ :each |
			elements
				replaceFrom: at
				to: at + each size - 1
				with: each
				startingAt: 1.
			at := at + each size ].
	self writeColumn: elements depth: depth + 1
]

{ #category : 'columns' }
DsRecordWriter >> writeNils: anArray depth: depth [

	self writeByte: 10.
	self writeSize: anArray size
]

{ #category : 'columns' }
DsRecordWriter >> writeObjects: anArray [

	| object |
	object := serialize value: anArray.
	self writeByte: 0.
	self writeSize: object size.
	self writeBytes: object
]

{ #category : 'columns' }
DsRecordWriter >> writePairs: anArray depth: depth [

	self writeByte: 5.
	self writeColumn: (anArray collect: [ :each | each key ]) depth: depth + 1.
	self writeColumn: (anArray collect: [ :each | each value ]) depth: depth + 1
]

{ #category : 'columns' }
DsRecordWriter >> writeRows: anArray width: width depth: depth [

	self writeByte: 6.
	self writeByte: width.
	1 to: width do: [ :index | self writeColumn: (anArray collect: [ :each | each at: index ]) depth: depth + 1 ]
]

{ #category : 'writing' }
DsRecordWriter >> writeSize: anInteger [

	| at |
	at := self reserve: 8.
	bytes
		integerAt: at
		put: anInteger
		size: 8
		signed: true
]

{ #category : 'columns' }
DsRecordWriter >> writeSome: anArray depth: depth [
	"Which elements are there, then those."

	self writeByte: 11.
	self writeBooleans: (anArray collect: [ :each | each isNotNil ]) depth: depth.
	self writeColumn: (anArray select: [ :each | each isNotNil ]) depth: depth
]

{ #category : 'columns' }
DsRecordWriter >> writeStrings: anArray depth: depth [

	self writeByte: 3.
	self writeCharactersOf: anArray
]

{ #category : 'columns' }
DsRecordWriter >> writeSymbols: anArray depth: depth [

	self writeByte: 4.
	self writeCharactersOf: anArray
]
