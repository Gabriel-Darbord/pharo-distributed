"
I test what tasks write for other tasks and what those read, in this image and without workers. The memory is short as often as a test wants.
"
Class {
	#name : 'DsExchangeTest',
	#superclass : 'TestCase',
	#instVars : [
		'directory',
		'memory',
		'runs',
		'random'
	],
	#category : 'Distributed-Tests-Collections',
	#package : 'Distributed-Tests',
	#tag : 'Collections'
}

{ #category : 'helpers' }
DsExchangeTest >> assertNothingIsLeftBut: count [
	"Only the files that tasks answered stay."

	self
		assert: (directory exists
				 ifTrue: [ directory files size ]
				 ifFalse: [ 0 ])
		equals: count
]

{ #category : 'helpers' }
DsExchangeTest >> exchange: pieces combiner: aCombiner partitions: count [
	"Answer the array of what each partition gives."

	| stored |
	stored := pieces collect: [ :each | self write: each to: (DsHashOutput partitions: count combiner: aCombiner) ].
	^ (1 to: count) collect: [ :index |
			  self
				  read: (DsPartsPiece parts: (stored flatCollect: [ :each | each partsAt: index ]) others: #(  ))
				  with: (DsGroupReader combiner: aCombiner) ]
]

{ #category : 'helpers' }
DsExchangeTest >> join: left with: right reader: aReader partitions: count [

	| output one other |
	output := DsHashOutput partitions: count combiner: nil.
	one := left collect: [ :each | self write: each to: output ].
	other := right collect: [ :each | self write: each to: output ].
	^ (1 to: count) flatCollect: [ :index |
			  self
				  read: (DsPartsPiece
						   parts: (one flatCollect: [ :each | each partsAt: index ])
						   others: (other flatCollect: [ :each | each partsAt: index ]))
				  with: aReader ]
]

{ #category : 'helpers' }
DsExchangeTest >> newRun [

	^ runs add: (DsRun directory: directory memory: memory)
]

{ #category : 'helpers' }
DsExchangeTest >> plainJoin: left with: right keepsLeft: keepsLeft keepsRight: keepsRight [

	^ Array streamContents: [ :stream |
			  left do: [ :each |
					  | others |
					  others := right select: [ :other | other key = each key ].
					  others do: [ :other |
							  stream nextPut: each key -> {
									  each value.
									  other value } ].
					  (others isEmpty and: [ keepsLeft ]) ifTrue: [
							  stream nextPut: each key -> {
									  each value.
									  nil } ] ].
			  keepsRight ifTrue: [
					  right reject: [ :other | left anySatisfy: [ :each | each key = other key ] ] thenDo: [ :other |
							  stream nextPut: other key -> {
									  nil.
									  other value } ] ] ]
]

{ #category : 'helpers' }
DsExchangeTest >> randomPairs: count keys: keyCount [

	^ (1 to: count) collect: [ :each | (random nextInteger: keyCount) -> each ]
]

{ #category : 'helpers' }
DsExchangeTest >> read: aPiece with: aReader [

	| run |
	run := self newRun.
	^ run execute: [ Array streamContents: [ :stream | aReader read: aPiece in: run into: [ :each | stream nextPut: each ] ] ]
]

{ #category : 'running' }
DsExchangeTest >> setUp [

	super setUp.
	directory := FileLocator temp asFileReference / ('distributed-test-' , UUID new asString).
	memory := DsMemory new.
	runs := OrderedCollection new.
	random := Random seed: 42
]

{ #category : 'helpers' }
DsExchangeTest >> shortMemoryEach: anInteger [

	memory := DsShortMemory new
		          period: anInteger;
		          yourself
]

{ #category : 'helpers' }
DsExchangeTest >> sort: pieces by: aFunction partitions: count [
	"Do what the job does with the pieces, and answer the elements of the partitions one after the other."

	| order stored exchange bounds parts |
	order := DsOrder function: aFunction.
	stored := pieces collect: [ :each | self write: each to: (DsSortOutput order: order) ].
	exchange := DsRangeExchange
		            label: ''
		            inputs: #(  )
		            output: (DsSortOutput order: order)
		            reader: (DsMergeReader order: order)
		            partitions: count.
	bounds := exchange boundsFrom: stored.
	self assert: bounds size < count.
	parts := stored collect: [ :each | each cutAt: bounds order: order ].
	^ (1 to: bounds size + 1) flatCollect: [ :index |
			  | range |
			  range := DsRange parts: (parts flatCollect: [ :each | each at: index ]).
			  index > 1 ifTrue: [ range low: (bounds at: index - 1) ].
			  index <= bounds size ifTrue: [ range high: (bounds at: index) ].
			  self read: range with: exchange reader ]
]

{ #category : 'helpers' }
DsExchangeTest >> sumsOf: pairs [

	| sums |
	sums := Dictionary new.
	pairs do: [ :each | sums at: each key put: (sums at: each key ifAbsent: [ 0 ]) + each value ].
	^ sums
]

{ #category : 'running' }
DsExchangeTest >> tearDown [

	directory ensureDeleteAll.
	super tearDown
]

{ #category : 'tests' }
DsExchangeTest >> testGroupWithShortMemory [

	| pairs result |
	self shortMemoryEach: 1.
	pairs := self randomPairs: 6000 keys: 40.
	result := (self exchange: { pairs } combiner: DsGrouper new partitions: 2) flatCollect: [ :each | each ].
	self assert: result size equals: (pairs collect: [ :each | each key ] as: Set) size.
	result do: [ :group |
			self
				assert: group value sorted
				equals: (pairs select: [ :each | each key = group key ] thenCollect: [ :each | each value ]) asArray ].
	self assertNothingIsLeftBut: 1
]

{ #category : 'tests' }
DsExchangeTest >> testHashSpreadsFollowingIntegers [

	| writer counts |
	writer := DsHashWriter in: self newRun partitions: 10.
	counts := ((1 to: 10000) collect: [ :each | writer indexOf: each ]) asBag.
	1 to: 10 do: [ :each | self assert: ((counts occurrencesOf: each) between: 800 and: 1200) ]
]

{ #category : 'tests' }
DsExchangeTest >> testJoin [

	| left right |
	left := (1 to: 300) collect: [ :each | each \\ 50 -> each ].
	right := (1 to: 40) collect: [ :each | each * 2 -> each printString ].
	#( 1000000 1 ) do: [ :period |
			#( false true ) do: [ :keepsLeft |
					#( false true ) do: [ :keepsRight |
							self shortMemoryEach: period.
							self
								assert: (self
										 join: {
												 (left first: 100).
												 (left allButFirst: 100) }
										 with: {
												 right.
												 #(  ) }
										 reader: (DsJoinReader keepsLeft: keepsLeft keepsRight: keepsRight)
										 partitions: 3) asBag
								equals: (self
										 plainJoin: left
										 with: right
										 keepsLeft: keepsLeft
										 keepsRight: keepsRight) asBag ] ] ]
]

{ #category : 'tests' }
DsExchangeTest >> testKeysOfOnePartitionAreElsewhereInTheNextLevel [
	"A partition that is cut again with the same hash would stay whole."

	| first second used |
	first := DsHashWriter in: self newRun partitions: 16 level: 0.
	second := DsHashWriter in: self newRun partitions: 16 level: 1.
	used := ((1 to: 10000) select: [ :each | (first indexOf: each) = 5 ]) collect: [ :each | second indexOf: each ].
	self assert: used asSet size equals: 16
]

{ #category : 'tests' }
DsExchangeTest >> testLostFile [

	| stored error |
	stored := self write: { (1 -> 2) } to: (DsHashOutput partitions: 1 combiner: nil).
	stored path asFileReference delete.
	error := [
		         self read: (DsPartsPiece parts: (stored partsAt: 1) others: #(  )) with: (DsGroupReader combiner: DsGrouper new).
		         nil ]
		         on: DsMissingData
		         do: [ :signaled | signaled ].
	self assert: error distributedDetails equals: {
			#missingData.
			stored storage.
			stored path }
]

{ #category : 'tests' }
DsExchangeTest >> testOneKeyWithShortMemory [
	"No cut makes a single key smaller. The task must go on all the same."

	| result |
	self shortMemoryEach: 1.
	result := (self exchange: { ((1 to: 5000) collect: [ :each | #same -> each ]) } combiner: DsGrouper new partitions: 4)
		          flatCollect: [ :each | each ].
	self assert: result size equals: 1.
	self assert: result first value sorted equals: (1 to: 5000) asArray
]

{ #category : 'tests' }
DsExchangeTest >> testReduceGivesOnePairForEachKey [

	| pairs result |
	pairs := self randomPairs: 5000 keys: 200.
	result := self
		          exchange: {
				          (pairs first: 2000).
				          #(  ).
				          (pairs allButFirst: 2000) }
		          combiner: (DsReducer block: [ :a :b | a + b ])
		          partitions: 7.
	self assert: (result flatCollect: [ :each | each ]) size equals: 200.
	self assert: (result flatCollect: [ :each | each ]) asDictionary equals: (self sumsOf: pairs)
]

{ #category : 'tests' }
DsExchangeTest >> testReduceWithShortMemory [

	| pairs result |
	self shortMemoryEach: 2.
	pairs := self randomPairs: 5000 keys: 600.
	result := self
		          exchange: {
				          (pairs first: 2000).
				          (pairs allButFirst: 2000) }
		          combiner: (DsReducer block: [ :a :b | a + b ])
		          partitions: 3.
	self assert: (result flatCollect: [ :each | each ]) size equals: (self sumsOf: pairs) size.
	self assert: (result flatCollect: [ :each | each ]) asDictionary equals: (self sumsOf: pairs).
	self assert: (runs sum: [ :each | each counters bytesSpilled ]) > 0.
	self assertNothingIsLeftBut: 2
]

{ #category : 'tests' }
DsExchangeTest >> testSort [

	#( 1000000 3 ) do: [ :period |
			| pieces |
			self shortMemoryEach: period.
			pieces := #( 3000 0 1 5000 ) collect: [ :size | (1 to: size) collect: [ :each | random nextInteger: 2000 ] ].
			self assert: (self sort: pieces by: nil partitions: 5) equals: (pieces flatCollect: [ :each | each ]) sorted ]
]

{ #category : 'tests' }
DsExchangeTest >> testSortByBlock [

	| pieces |
	pieces := {
		          (1 to: 1000).
		          (500 to: 1500) } collect: [ :each | each collect: [ :one | one printString ] ].
	self
		assert: (self sort: pieces by: [ :a :b | a size > b size or: [ a size = b size and: [ a <= b ] ] ] partitions: 3)
		equals: ((pieces flatCollect: [ :each | each ]) sorted: [ :a :b | a size > b size or: [ a size = b size and: [ a <= b ] ] ])
]

{ #category : 'tests' }
DsExchangeTest >> testSortOfNothing [

	self assertEmpty: (self sort: #( #(  ) #(  ) ) by: nil partitions: 4)
]

{ #category : 'tests' }
DsExchangeTest >> testSortOfOneValue [
	"No bound cuts equal elements: they are all in one partition, and once."

	self
		assert: (self
				 sort: {
						 (Array new: 2000 withAll: 7).
						 (Array new: 10 withAll: 7) }
				 by: nil
				 partitions: 4)
		equals: (Array new: 2010 withAll: 7)
]

{ #category : 'tests' }
DsExchangeTest >> testSortWithManyRuns [
	"More runs than are read together."

	| elements |
	self shortMemoryEach: 1.
	elements := (1 to: 30000) collect: [ :each | random nextInteger: 100000 ].
	self assert: (self sort: { elements } by: nil partitions: 2) equals: elements sorted.
	self assertNothingIsLeftBut: 1
]

{ #category : 'helpers' }
DsExchangeTest >> write: elements to: anOutput [
	"Do what a task does with its elements, and answer what it leaves for others."

	| run |
	run := self newRun.
	^ run execute: [
			  | target adder |
			  target := anOutput openIn: run.
			  adder := target adder.
			  elements do: [ :each | adder value: each ].
			  target finish ]
]
