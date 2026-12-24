"
I write what is known of a collection that keeps its partitions, as text: how much there is, then a line for each partition, the largest first, with its size, how often it was used and where it is.

	kept := (pool partition: (1 to: 1000)) keep.
	kept sum.
	(DsKeptReport on: kept kept) text

The bar of a partition shows its size beside that of the largest one.
"
Class {
	#name : 'DsKeptReport',
	#superclass : 'Object',
	#instVars : [
		'kept'
	],
	#category : 'Distributed-Keeping',
	#package : 'Distributed',
	#tag : 'Keeping'
}

{ #category : 'private' }
DsKeptReport class >> cellsOf: aKept [

	^ {
		  aKept countText.
		  aKept rows printString.
		  (DsJobReport textOfBytes: aKept memoryBytes).
		  (DsJobReport textOfBytes: aKept diskBytes).
		  aKept uses printString.
		  aKept skew text.
		  aKept title }
]

{ #category : 'instance creation' }
DsKeptReport class >> on: aKept [

	^ self new
		  setKept: aKept;
		  yourself
]

{ #category : 'text' }
DsKeptReport class >> textOfAll: aCollection [
	"Answer a line for each DsKept, with the largest partition beside the middle one as its skew."

	aCollection ifEmpty: [ ^ 'Nothing is kept.' ].
	^ String streamContents: [ :stream |
			  (DsTextTable
				   titles: #( 'partitions' 'records' 'in memory' 'on disk' 'uses' 'skew' 'collection' )
				   rows: (aCollection collect: [ :each | self cellsOf: each ] as: Array)) printTableOn: stream ]
]

{ #category : 'private' }
DsKeptReport >> barOf: aRecord beside: largest [

	^ String new: (aRecord bytes * 20 / (largest max: 1)) rounded withAll: $#
]

{ #category : 'private' }
DsKeptReport >> cellsOf: aRecord beside: largest [

	^ {
		  aRecord index printString.
		  aRecord rows printString.
		  (DsJobReport textOfBytes: aRecord bytes).
		  aRecord uses printString.
		  ((self barOf: aRecord beside: largest) padRightTo: 20).
		  aRecord placeText }
]

{ #category : 'accessing' }
DsKeptReport >> lineCount [
	"How many partitions get a line. The others are smaller than these."

	^ 20
]

{ #category : 'private' }
DsKeptReport >> printPartitionsOn: aStream [

	| records shown |
	records := kept records sort: [ :a :b | a bytes >= b bytes ].
	records ifEmpty: [ ^ self ].
	shown := records first: (self lineCount min: records size).
	aStream cr.
	(DsTextTable
		 titles: #( 'partition' 'records' 'size' 'uses' '' 'place' )
		 rows: (shown collect: [ :each | self cellsOf: each beside: records first bytes ] as: Array)) printTableOn: aStream.
	records size > shown size ifTrue: [
			aStream
				nextPutAll: 'and ';
				print: records size - shown size;
				nextPutAll: ' smaller ones';
				cr ]
]

{ #category : 'private' }
DsKeptReport >> printSkewOn: aStream [

	| skew |
	skew := kept skew.
	skew isLarge ifFalse: [ ^ self ].
	aStream
		nextPutAll: 'Skewed: the largest partition has ';
		nextPutAll: (DsJobReport textOfBytes: skew largest);
		nextPutAll: ', the one in the middle ';
		nextPutAll: (DsJobReport textOfBytes: skew middle);
		nextPut: $.;
		cr
]

{ #category : 'private' }
DsKeptReport >> printTotalsOn: aStream [

	aStream
		nextPutAll: kept title;
		cr;
		nextPutAll: ('{1} partitions, {2} records. In memory: {3}. On disk: {4}. Used by {5} tasks.' format: {
						 kept countText.
						 kept rows.
						 (DsJobReport textOfBytes: kept memoryBytes).
						 (DsJobReport textOfBytes: kept diskBytes).
						 kept uses });
		cr
]

{ #category : 'initialization' }
DsKeptReport >> setKept: aKept [

	kept := aKept
]

{ #category : 'accessing' }
DsKeptReport >> text [

	^ String streamContents: [ :stream |
			  self printTotalsOn: stream.
			  self printSkewOn: stream.
			  self printPartitionsOn: stream ]
]
