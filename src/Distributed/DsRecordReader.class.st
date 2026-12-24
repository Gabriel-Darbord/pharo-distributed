"
I answer the records that a DsRecordWriter wrote.

	DsRecordReader recordsFrom: (DsRecordWriter bytesOf: #( 1 2 3 ))
"
Class {
	#name : 'DsRecordReader',
	#superclass : 'Object',
	#instVars : [
		'bytes',
		'position'
	],
	#category : 'Distributed-Sending',
	#package : 'Distributed',
	#tag : 'Sending'
}

{ #category : 'private' }
DsRecordReader class >> integerReaders [
	"See DsRecordWriter class>>#integerWriters."

	^ #( read8Bits:at: read16Bits:at: nil read32Bits:at: nil nil nil read64Bits:at: )
]

{ #category : 'private' }
DsRecordReader class >> readers [
	"At the place of a kind of column plus one, what reads it."

	^ #( nextObjects nextIntegers nextFloats nextStrings nextSymbols nextPairs nextRows nextLists nextDates nextBooleans nextNils
	     nextSome )
]

{ #category : 'converting' }
DsRecordReader class >> recordsFrom: aByteArray [

	^ self new
		  setBytes: aByteArray;
		  nextColumn
]

{ #category : 'reading' }
DsRecordReader >> nextBooleans [

	| result |
	result := Array new: self nextSize.
	1 to: result size do: [ :index | result at: index put: (bytes at: position + index - 1) = 1 ].
	position := position + result size.
	^ result
]

{ #category : 'private' }
DsRecordReader >> nextByte [

	| byte |
	byte := bytes at: position.
	position := position + 1.
	^ byte
]

{ #category : 'reading' }
DsRecordReader >> nextColumn [

	^ self perform: (self class readers at: self nextByte + 1)
]

{ #category : 'reading' }
DsRecordReader >> nextDates [

	| days offsets |
	self nextByte.
	days := self nextIntegers.
	self nextByte.
	offsets := self nextIntegers.
	^ days with: offsets collect: [ :day :offset | Date julianDayNumber: day offset: offset asSeconds ]
]

{ #category : 'reading' }
DsRecordReader >> nextFloats [

	| result |
	result := Array new: self nextSize.
	1 to: result size do: [ :index |
			result at: index put: (bytes doubleAt: position).
			position := position + 8 ].
	^ result
]

{ #category : 'reading' }
DsRecordReader >> nextIntegers [

	| result width |
	result := Array new: self nextSize.
	width := self nextByte.
	self perform: (self class integerReaders at: width) with: result with: position - 1.
	position := position + (result size * width).
	^ result
]

{ #category : 'reading' }
DsRecordReader >> nextLists [

	| sizes elements start |
	self nextByte.
	sizes := self nextIntegers.
	elements := self nextColumn.
	start := 1.
	^ sizes collect: [ :count |
			  | list |
			  list := elements copyFrom: start to: start + count - 1.
			  start := start + count.
			  list ]
]

{ #category : 'reading' }
DsRecordReader >> nextNils [

	^ Array new: self nextSize
]

{ #category : 'reading' }
DsRecordReader >> nextObjects [

	| count start |
	count := self nextSize.
	start := position.
	position := position + count.
	^ DsSerializer fuelObjectFrom: (bytes copyFrom: start to: position - 1)
]

{ #category : 'reading' }
DsRecordReader >> nextPairs [

	| keys |
	keys := self nextColumn.
	^ keys with: self nextColumn collect: [ :key :value | key -> value ]
]

{ #category : 'reading' }
DsRecordReader >> nextRows [

	| width rows |
	width := self nextByte.
	1 to: width do: [ :place |
			| column |
			column := self nextColumn.
			rows ifNil: [ rows := (1 to: column size) collect: [ :index | Array new: width ] ].
			1 to: column size do: [ :index | (rows at: index) at: place put: (column at: index) ] ].
	^ rows
]

{ #category : 'private' }
DsRecordReader >> nextSize [

	| result |
	result := bytes integerAt: position size: 8 signed: true.
	position := position + 8.
	^ result
]

{ #category : 'reading' }
DsRecordReader >> nextSome [

	| present others at |
	self nextByte.
	present := self nextBooleans.
	others := self nextColumn.
	at := 0.
	^ present collect: [ :isThere | isThere ifTrue: [ others at: (at := at + 1) ] ]
]

{ #category : 'reading' }
DsRecordReader >> nextStrings [

	| sizes last |
	self nextByte.
	sizes := self nextIntegers.
	self nextSize.
	1 to: sizes size do: [ :index |
			| count |
			count := sizes at: index.
			count < 0 ifFalse: [
					last := (ByteString new: count)
						        replaceFrom: 1
						        to: count
						        with: bytes
						        startingAt: position;
						        yourself.
					position := position + count ].
			sizes at: index put: last ].
	^ sizes
]

{ #category : 'reading' }
DsRecordReader >> nextSymbols [

	^ self nextStrings collect: [ :each | each asSymbol ]
]

{ #category : 'integers' }
DsRecordReader >> read16Bits: anArray at: start [

	| offset |
	offset := start.
	1 to: anArray size do: [ :index |
			anArray at: index put: (bytes int16AtOffset: offset).
			offset := offset + 2 ]
]

{ #category : 'integers' }
DsRecordReader >> read32Bits: anArray at: start [

	| offset |
	offset := start.
	1 to: anArray size do: [ :index |
			anArray at: index put: (bytes int32AtOffset: offset).
			offset := offset + 4 ]
]

{ #category : 'integers' }
DsRecordReader >> read64Bits: anArray at: start [

	| offset |
	offset := start.
	1 to: anArray size do: [ :index |
			anArray at: index put: (bytes int64AtOffset: offset).
			offset := offset + 8 ]
]

{ #category : 'integers' }
DsRecordReader >> read8Bits: anArray at: start [

	1 to: anArray size do: [ :index | anArray at: index put: (bytes int8AtOffset: start + index - 1) ]
]

{ #category : 'initialization' }
DsRecordReader >> setBytes: aByteArray [

	bytes := aByteArray.
	position := 1
]
