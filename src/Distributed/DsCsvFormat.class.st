"
I say how the lines of a CSV file become rows. A row is an array.

Without columns, a row has every field of the line, as strings. With columns, it has only these ones, in the order in which they were named, converted: reading only what is needed is also faster.

```smalltalk
format := DsCsvFormat new
	hasHeader: true;
	column: 1 as: #integer;
	column: 4 as: #float;
	column: 2 as: [ :text | text asUppercase ];
	yourself.
(pool csv: 'sales.csv' format: format) asArray
```

The types are #string, #integer, #float, #decimal, which answers an exact ScaledDecimal, and #date, for 1998-12-01. A block gets the text of the field. An empty field is nil, but for #string and for a block, which get an empty string.

A record is one line. A quoted field may hold separators and doubled quotes, and no end of line: a file that has some must be read another way, and I signal an error when I meet one.
"
Class {
	#name : 'DsCsvFormat',
	#superclass : 'Object',
	#instVars : [
		'separator',
		'quote',
		'hasHeader',
		'columns',
		'encoding'
	],
	#category : 'Distributed-Sources',
	#package : 'Distributed',
	#tag : 'Sources'
}

{ #category : 'accessing' }
DsCsvFormat class >> types [

	^ #( #string #integer #float #decimal #date )
]

{ #category : 'accessing' }
DsCsvFormat >> column: anInteger as: aTypeOrBlock [
	"Take this column, where the first one is 1."

	| function |
	function := aTypeOrBlock isSymbol
		            ifTrue: [
				            (self class types includes: aTypeOrBlock) ifFalse: [
					            DsError signal: 'There is no type ' , aTypeOrBlock printString ].
				            aTypeOrBlock ]
		            ifFalse: [ aTypeOrBlock distributedFunction ].
	columns := columns copyWith: anInteger -> function
]

{ #category : 'accessing' }
DsCsvFormat >> columns [

	^ columns
]

{ #category : 'accessing' }
DsCsvFormat >> encoding [

	^ encoding
]

{ #category : 'accessing' }
DsCsvFormat >> encoding: aString [
	"nil for UTF-8."

	encoding := aString
]

{ #category : 'accessing' }
DsCsvFormat >> hasHeader [

	^ hasHeader
]

{ #category : 'accessing' }
DsCsvFormat >> hasHeader: aBoolean [
	"Whether the first line of each file is no row."

	hasHeader := aBoolean
]

{ #category : 'initialization' }
DsCsvFormat >> initialize [

	super initialize.
	separator := $,.
	quote := $".
	hasHeader := false.
	columns := #(  )
]

{ #category : 'writing' }
DsCsvFormat >> lineOf: aRow [
	"Answer the line of a file for these values. Use it before #writeLinesTo:."

	^ String streamContents: [ :stream | aRow do: [ :each | self write: each on: stream ] separatedBy: [ stream nextPut: separator ] ]
]

{ #category : 'accessing' }
DsCsvFormat >> quote [

	^ quote
]

{ #category : 'accessing' }
DsCsvFormat >> quote: aCharacter [
	"nil when the file quotes nothing."

	quote := aCharacter
]

{ #category : 'accessing' }
DsCsvFormat >> separator [

	^ separator
]

{ #category : 'accessing' }
DsCsvFormat >> separator: aCharacter [

	separator := aCharacter
]

{ #category : 'writing' }
DsCsvFormat >> write: aValue on: aStream [

	| text |
	text := aValue ifNil: [ '' ] ifNotNil: [ aValue asString ].
	(text anySatisfy: [ :each | each = quote or: [ each = separator or: [ each = Character cr or: [ each = Character lf ] ] ] ])
		ifFalse: [ ^ aStream nextPutAll: text ].
	(quote isNil or: [ (text includes: Character lf) or: [ text includes: Character cr ] ]) ifTrue: [
		DsError signal: 'This value cannot be one field of a line: ' , (text printString contractTo: 80) ].
	aStream nextPut: quote.
	text do: [ :each |
			each = quote ifTrue: [ aStream nextPut: quote ].
			aStream nextPut: each ].
	aStream nextPut: quote
]
