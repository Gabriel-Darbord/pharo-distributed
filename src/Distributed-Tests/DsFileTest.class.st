"
I test the text and CSV files that jobs read and write.
"
Class {
	#name : 'DsFileTest',
	#superclass : 'TestCase',
	#instVars : [
		'pool',
		'directory'
	],
	#category : 'Distributed-Tests-Collections',
	#package : 'Distributed-Tests',
	#tag : 'Collections'
}

{ #category : 'accessing' }
DsFileTest class >> resources [

	^ { DsPoolResource }
]

{ #category : 'helpers' }
DsFileTest >> file: aString bytes: aByteArray [

	| file |
	file := directory / aString.
	file binaryWriteStreamDo: [ :stream | stream nextPutAll: aByteArray ].
	^ file
]

{ #category : 'helpers' }
DsFileTest >> linesOf: aFile by: count [
	"Answer the lines that each piece of this many bytes gives, as one array."

	^ Array streamContents: [ :stream |
			  0 to: aFile size - 1 by: count do: [ :start |
			  (DsTextPiece path: aFile fullName from: start to: start + count) do: [ :each | stream nextPut: each ] ] ]
]

{ #category : 'helpers' }
DsFileTest >> rowOf: aLine format: aFormat [

	^ (DsCsvParser on: aFormat) rowOf: aLine
]

{ #category : 'running' }
DsFileTest >> setUp [

	super setUp.
	pool := DsPoolResource current pool.
	directory := FileLocator temp asFileReference / ('distributed-test-' , UUID new asString).
	directory ensureCreateDirectory
]

{ #category : 'running' }
DsFileTest >> tearDown [

	directory ensureDeleteAll.
	super tearDown
]

{ #category : 'tests - text' }
DsFileTest >> testByteOrderMark [

	self file: 'lines.txt' bytes: #[ 239 187 191 97 10 98 ].
	self assert: (pool linesOf: directory / 'lines.txt') asArray equals: #( 'a' 'b' )
]

{ #category : 'tests - text' }
DsFileTest >> testCutInTheMiddleOfACharacter [

	| lines text |
	lines := self wideLines.
	text := self file: 'lines.txt' bytes: (String lf join: lines) utf8Encoded.
	1 to: text size + 1 do: [ :count | self assert: (self linesOf: text by: count) equals: lines asArray ]
]

{ #category : 'tests - text' }
DsFileTest >> testDirectory [

	self file: 'b.txt' bytes: 'b' utf8Encoded.
	self file: 'a.txt' bytes: 'a' utf8Encoded.
	self file: 'empty.txt' bytes: #[  ].
	self file: '_SUCCESS' bytes: 'no' utf8Encoded.
	self file: '.hidden' bytes: 'no' utf8Encoded.
	self assert: (pool linesOf: directory) asArray equals: #( 'a' 'b' )
]

{ #category : 'tests - text' }
DsFileTest >> testEachLineIsInOnePiece [
	"Whatever the place where the file is cut."

	| lines text |
	lines := #( 'one' '' 'three' '' '' 'a longer line' 'x' ).
	{
		((String lf join: lines) , String lf).
		(String lf join: lines).
		((String crlf join: lines) , String crlf) } do: [ :each |
			text := self file: 'lines.txt' bytes: each utf8Encoded.
			1 to: text size + 1 do: [ :count | self assert: (self linesOf: text by: count) equals: lines ].
			text delete ]
]

{ #category : 'tests - writing' }
DsFileTest >> testFailedWriteLeavesNoFile [

	self
		should: [ ((pool partition: (1 to: 100)) collect: [ :each | 1 / (each - 90) ]) writeLinesTo: directory / 'out' ]
		raise: DsRemoteError.
	self assertEmpty: (directory / 'out') files
]

{ #category : 'tests - csv' }
DsFileTest >> testFieldsThatAreNoNumbers [
	"A malformed file gives an error, not another number."

	| parser |
	parser := DsCsvParser on: DsCsvFormat new.
	#( '.' '-.' '-' '..' '1-2' 'e5' '16r1F' '1_000' '1.5s2' '................' ) do: [ :each |
		self should: [ parser floatIn: each from: 1 to: each size ] raise: DsError ].
	#( '.' '-.' '+.' '-' '1.2.3' '1.-5' ) do: [ :each | self should: [ parser decimalIn: each from: 1 to: each size ] raise: DsError ].
	self assert: (parser decimalIn: '.5' from: 1 to: 2) equals: 0.5s1
]

{ #category : 'tests - text' }
DsFileTest >> testFileThatGoesAway [
	"It was there when the job was described. No other task can make it again: the job says it at once."

	| lines |
	lines := pool linesOf: (self file: 'lines.txt' bytes: 'a' utf8Encoded).
	(directory / 'lines.txt') delete.
	self should: [ lines size ] raise: DsRemoteError
]

{ #category : 'tests - csv' }
DsFileTest >> testFloatsAreThoseThatPharoReads [

	| parser random |
	parser := DsCsvParser on: DsCsvFormat new.
	random := Random seed: 7.
	#( '0.1' '-0.3' '1e22' '123456789.123456789' '5' '-2.5e-3' '99999999999999' '0.00000000000001' )
	, ((1 to: 500) collect: [ :each | (random nextInteger: 1000000) printString , '.' , (random nextInteger: 10000) printString ])
		do: [ :each | self assert: (parser floatIn: each from: 1 to: each size) equals: each asNumber asFloat ]
]

{ #category : 'tests - csv' }
DsFileTest >> testFloatsOfOtherLanguages [

	| parser |
	parser := DsCsvParser on: DsCsvFormat new.
	{
		('1e+16' -> 1.0e16).
		('1.5E-3' -> 1.5e-3).
		('-2E5' -> -2.0e5).
		('-.5' -> -0.5).
		('5.' -> 5.0) } do: [ :each | self assert: (parser floatIn: each key from: 1 to: each key size) equals: each value ].
	#( '1e+' '1e+-5' '1+5' 'e+5' ) do: [ :each | self should: [ parser floatIn: each from: 1 to: each size ] raise: DsError ]
]

{ #category : 'tests - csv' }
DsFileTest >> testHeaderIsSkippedInEachFile [

	self file: 'a.csv' bytes: ('n,m' , String lf , '1,2') utf8Encoded.
	self file: 'b.csv' bytes: ('n,m' , String lf , '3,4' , String lf) utf8Encoded.
	self
		assert: (pool csv: directory format: (DsCsvFormat new
					  hasHeader: true;
					  column: 1 as: #integer;
					  yourself)) asArray
		equals: #( #( 1 ) #( 3 ) ).
	self assert: (pool csv: directory / 'a.csv') asArray equals: #( #( 'n' 'm' ) #( '1' '2' ) )
]

{ #category : 'tests - text' }
DsFileTest >> testLineLongerThanWhatIsReadAtOnce [

	| long |
	long := String new: 1500000 withAll: $x.
	self
		assert: (self linesOf: (self file: 'lines.txt' bytes: ('a' , String lf , long , String lf , 'b') utf8Encoded) by: 1000000)
		equals: {
				'a'.
				long.
				'b' }
]

{ #category : 'tests - csv' }
DsFileTest >> testLineOfReadsBack [

	| format row |
	format := DsCsvFormat new.
	row := #( 'a' 'b,c' 'd"e' '' '"' ).
	self assert: (self rowOf: (format lineOf: row) format: format) equals: row.
	self should: [ format lineOf: { ('a' , String lf) } ] raise: DsError
]

{ #category : 'tests - csv' }
DsFileTest >> testLinesThatAreRefused [

	| integers |
	integers := DsCsvFormat new
		            column: 2 as: #integer;
		            yourself.
	#( '1' '1,x' '1,2.5' '1,-' '1,"2' '1,"' '1,"""' '"1"2,3' ) do: [ :each | self should: [ self rowOf: each format: integers ] raise: DsError ].
	self should: [ (DsCsvParser on: DsCsvFormat new) floatIn: '1.2.3' from: 1 to: 5 ] raise: DsError.
	self should: [ DsCsvFormat new column: 1 as: #number ] raise: DsError
]

{ #category : 'tests - text' }
DsFileTest >> testNoFile [

	self should: [ pool linesOf: directory / 'none' ] raise: DsError
]

{ #category : 'tests - text' }
DsFileTest >> testOtherEncoding [

	self file: 'lines.txt' bytes: #[ 233 10 97 ].
	self assert: (pool linesOf: directory / 'lines.txt' encoding: #latin1) asArray equals: {
			self wideLines first.
			'a' }
]

{ #category : 'tests - csv' }
DsFileTest >> testRowOfStrings [

	{
		('1,2,3' -> #( '1' '2' '3' )).
		('' -> #( '' )).
		('a,,' -> #( 'a' '' '' )).
		('"a,b","c""d",e' -> #( 'a,b' 'c"d' 'e' )).
		('x,"y",' -> #( 'x' 'y' '' )).
		('"",""""' -> #( '' '"' )) } do: [ :each | self assert: (self rowOf: each key format: DsCsvFormat new) equals: each value ]
]

{ #category : 'tests - csv' }
DsFileTest >> testTypedColumns [

	| format |
	format := DsCsvFormat new
		          separator: $|;
		          column: 1 as: #integer;
		          column: 4 as: #decimal;
		          column: 2 as: #date;
		          column: 3 as: #float;
		          column: 5 as: [ :text | text size ];
		          yourself.
	self assert: (self rowOf: '-12|1998-12-01|0.07|10.50|abc|' format: format) equals: {
			-12.
			10.50s2.
			(Date year: 1998 month: 12 day: 1).
			0.07.
			3 }.
	self assert: (self rowOf: '||||' format: format) equals: #( nil nil nil nil 0 )
]

{ #category : 'tests - writing' }
DsFileTest >> testWriteAndRead [

	| lines files |
	lines := (1 to: 50) collect: [ :each | self wideLines second , each printString ].
	files := (pool partition: lines into: 3) writeLinesTo: directory / 'out'.
	self
		assert: (files files collect: [ :each | each basename ]) asSortedCollection asArray
		equals: #( 'part-00001.txt' 'part-00002.txt' 'part-00003.txt' ).
	self assert: (pool linesOf: files) asArray equals: lines
]

{ #category : 'tests - writing' }
DsFileTest >> testWriteOverSomething [

	self file: 'a.txt' bytes: 'a' utf8Encoded.
	self should: [ (pool partition: #( 1 )) writeLinesTo: directory ] raise: DsError.
	self assert: directory files size equals: 1
]

{ #category : 'helpers' }
DsFileTest >> wideLines [
	"Characters of one, two and three bytes in UTF-8."

	^ {
		  (String with: (Character value: 233)).
		  (String with: (Character value: 26085) with: (Character value: 26412)).
		  (String with: $a with: (Character value: 233) with: $b) }
]
