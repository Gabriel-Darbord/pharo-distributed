"
I make the rows of one piece of a CSV file, as a DsCsvFormat says. I keep what is worth keeping from one line to the next, so each task has its own.

```smalltalk
(DsCsvParser on: DsCsvFormat new) rowOf: '1,""Smith, Jo"",x'
```
"
Class {
	#name : 'DsCsvParser',
	#superclass : 'Object',
	#instVars : [
		'separator',
		'quote',
		'converters',
		'indexes',
		'starts',
		'stops',
		'last',
		'dates'
	],
	#category : 'Distributed-Sources',
	#package : 'Distributed',
	#tag : 'Sources'
}

{ #category : 'instance creation' }
DsCsvParser class >> on: aFormat [

	^ self new
		  setFormat: aFormat;
		  yourself
]

{ #category : 'accessing' }
DsCsvParser class >> powersOfTen [

	^ #( 1.0e1 1.0e2 1.0e3 1.0e4 1.0e5 1.0e6 1.0e7 1.0e8 1.0e9 1.0e10 1.0e11 1.0e12 1.0e13 1.0e14 1.0e15 1.0e16 )
]

{ #category : 'converting' }
DsCsvParser >> converterOf: aTypeOrFunction [
	"Answer a block that takes a line and the bounds of the field in it."

	aTypeOrFunction = #string ifTrue: [ ^ [ :line :from :to | line copyFrom: from to: to ] ].
	aTypeOrFunction = #integer ifTrue: [ ^ [ :line :from :to | self integerIn: line from: from to: to ] ].
	aTypeOrFunction = #float ifTrue: [ ^ [ :line :from :to | self floatIn: line from: from to: to ] ].
	aTypeOrFunction = #decimal ifTrue: [ ^ [ :line :from :to | self decimalIn: line from: from to: to ] ].
	aTypeOrFunction = #date ifTrue: [ ^ [ :line :from :to | self dateIn: line from: from to: to ] ].
	^ [ :line :from :to | aTypeOrFunction value: (line copyFrom: from to: to) ]
]

{ #category : 'converting' }
DsCsvParser >> dateIn: aLine from: start to: stop [
	"A file has few different dates and many times each."

	start > stop ifTrue: [ ^ nil ].
	^ dates at: (aLine copyFrom: start to: stop) ifAbsent: [
			  | text |
			  text := aLine copyFrom: start to: stop.
			  dates size > 100000 ifTrue: [ dates removeAll ].
			  dates at: text put: (Date readFrom: text readStream pattern: 'yyyy-mm-dd') ]
]

{ #category : 'converting' }
DsCsvParser >> decimalIn: aLine from: start to: stop [

	| point number |
	start > stop ifTrue: [ ^ nil ].
	point := aLine indexOf: $. startingAt: start.
	(point = 0 or: [ point > stop ]) ifTrue: [ ^ ScaledDecimal newFromNumber: (self integerIn: aLine from: start to: stop) scale: 0 ].
	start = stop ifTrue: [ "A point alone" self refuseNumber: (aLine copyFrom: start to: stop) ].
	number := self integerIn: (aLine copyFrom: start to: point - 1) , (aLine copyFrom: point + 1 to: stop) from: 1 to: stop - start.
	^ ScaledDecimal newFromNumber: number / (10 raisedTo: stop - point) scale: stop - point
]

{ #category : 'converting' }
DsCsvParser >> floatIn: aLine from: start to: stop [
	"Up to 15 digits, the digits as an integer and the power of ten are exact as floats, so that one division rounds once, as it must. Any other number is left to Pharo."

	| digits decimals index isNegative |
	start > stop ifTrue: [ ^ nil ].
	stop - start > 14 ifTrue: [ ^ self otherFloatIn: aLine from: start to: stop ].
	index := start.
	isNegative := (aLine at: index) = $-.
	isNegative ifTrue: [ index := index + 1 ].
	index > stop ifTrue: [ self refuseNumber: (aLine copyFrom: start to: stop) ].
	digits := 0.
	decimals := nil.
	index to: stop do: [ :each |
			| digit |
			digit := (aLine at: each) asInteger - 48.
			(digit between: 0 and: 9)
				ifTrue: [ digits := digits * 10 + digit ]
				ifFalse: [
						(digit = -2 and: [ decimals isNil ]) ifFalse: [ ^ self otherFloatIn: aLine from: start to: stop ].
						decimals := stop - each ] ].
	(decimals isNotNil and: [ index = stop ]) ifTrue: [ "A point alone" self refuseNumber: (aLine copyFrom: start to: stop) ].
	digits := digits asFloat.
	(decimals isNil or: [ decimals = 0 ]) ifFalse: [ digits := digits / (self class powersOfTen at: decimals) ].
	^ isNegative
		  ifTrue: [ digits negated ]
		  ifFalse: [ digits ]
]

{ #category : 'converting' }
DsCsvParser >> integerIn: aLine from: start to: stop [

	| value index isNegative |
	start > stop ifTrue: [ ^ nil ].
	index := start.
	isNegative := (aLine at: index) = $-.
	(isNegative or: [ (aLine at: index) = $+ ]) ifTrue: [ index := index + 1 ].
	index > stop ifTrue: [ self refuseNumber: (aLine copyFrom: start to: stop) ].
	value := 0.
	index to: stop do: [ :each |
			| digit |
			digit := (aLine at: each) asInteger - 48.
			(digit between: 0 and: 9) ifFalse: [ self refuseNumber: (aLine copyFrom: start to: stop) ].
			value := value * 10 + digit ].
	^ isNegative
		  ifTrue: [ value negated ]
		  ifFalse: [ value ]
]

{ #category : 'converting' }
DsCsvParser >> otherFloatIn: aLine from: start to: stop [
	"Pharo also reads 16r1F, 1_000 and 1.5s2, which are no numbers of a CSV file, and does not read 1E5 and 1e+16, which other languages write."

	| text stream value |
	text := aLine copyFrom: start to: stop.
	((text allSatisfy: [ :each | each isDigit or: [ '+-.eE' includes: each ] ]) and: [ (text includesSubstring: '+-') not ])
		ifFalse: [ self refuseNumber: text ].
	stream := (text asLowercase copyReplaceAll: 'e+' with: 'e') readStream.
	value := NumberParser parse: stream onError: [ self refuseNumber: text ].
	stream atEnd ifFalse: [ self refuseNumber: text ].
	^ value asFloat
]

{ #category : 'private' }
DsCsvParser >> quotedFieldFrom: aStream of: aLine [
	"The first quote was read. Read up to the separator after the last one."

	^ String streamContents: [ :field |
			  [
				  aStream atEnd ifTrue: [ self refuseOpenQuoteIn: aLine ].
				  field nextPutAll: (aStream upTo: quote).
				  (aLine at: aStream position) = quote ifFalse: [ self refuseOpenQuoteIn: aLine ].
				  aStream peekFor: quote ] whileTrue: [ field nextPut: quote ].
			  (aStream atEnd or: [ aStream peekFor: separator ]) ifFalse: [ self refuse: aLine because: 'has text after a closing quote' ] ]
]

{ #category : 'private' }
DsCsvParser >> quotedFieldsOf: aLine [

	| fields stream |
	fields := OrderedCollection new.
	stream := aLine readStream.
	[
		fields addLast: ((stream peekFor: quote)
				 ifTrue: [ self quotedFieldFrom: stream of: aLine ]
				 ifFalse: [ stream upTo: separator ]).
		stream atEnd ] whileFalse.
	aLine last = separator ifTrue: [ fields addLast: '' ].
	^ fields
]

{ #category : 'private' }
DsCsvParser >> refuse: aLine because: aReason [

	DsError signal: 'A line of the CSV file ' , aReason , ': ' , (aLine contractTo: 200)
]

{ #category : 'private' }
DsCsvParser >> refuseNumber: aString [

	DsError signal: 'A field of the CSV file is not a number: ' , (aString printString contractTo: 80)
]

{ #category : 'private' }
DsCsvParser >> refuseOpenQuoteIn: aLine [

	self refuse: aLine because: 'has a quote that is not closed: a field over several lines cannot be read'
]

{ #category : 'parsing' }
DsCsvParser >> rowOf: aLine [

	(quote isNotNil and: [ (aLine indexOf: quote) > 0 ]) ifTrue: [ ^ self rowOfFields: (self quotedFieldsOf: aLine) ].
	self splitFrom: aLine.
	indexes ifEmpty: [ ^ (1 to: starts size) collect: [ :index | aLine copyFrom: (starts at: index) to: (stops at: index) ] ].
	starts size < last ifTrue: [ self refuse: aLine because: 'has less than ' , last printString , ' columns' ].
	^ indexes
		  with: converters
		  collect: [ :index :converter | converter value: aLine value: (starts at: index) value: (stops at: index) ]
]

{ #category : 'private' }
DsCsvParser >> rowOfFields: fields [

	indexes ifEmpty: [ ^ fields asArray ].
	fields size < last ifTrue: [ self refuse: (separator join: fields) because: 'has less than ' , last printString , ' columns' ].
	^ indexes with: converters collect: [ :index :converter |
			  | field |
			  field := fields at: index.
			  converter value: field value: 1 value: field size ]
]

{ #category : 'initialization' }
DsCsvParser >> setFormat: aFormat [

	separator := aFormat separator.
	quote := aFormat quote.
	indexes := aFormat columns collect: [ :each | each key ] as: Array.
	converters := aFormat columns collect: [ :each | self converterOf: each value ] as: Array.
	last := indexes ifEmpty: [ SmallInteger maxVal ] ifNotEmpty: [ indexes max ].
	starts := OrderedCollection new.
	stops := OrderedCollection new.
	dates := Dictionary new
]

{ #category : 'private' }
DsCsvParser >> splitFrom: aLine [
	"Find the bounds of the fields, up to the last one that is wanted."

	| from to |
	starts removeAll.
	stops removeAll.
	from := 1.
	[
		to := aLine indexOf: separator startingAt: from.
		starts addLast: from.
		stops addLast: (to = 0
				 ifTrue: [ aLine size ]
				 ifFalse: [ to - 1 ]).
		from := to + 1.
		to > 0 and: [ starts size < last ] ] whileTrue
]
