"
I compare what a pool of workers computes with what a plain collection answers.
"
Class {
	#name : 'DsCollectionTest',
	#superclass : 'TestCase',
	#instVars : [
		'pool'
	],
	#category : 'Distributed-Tests-Collections',
	#package : 'Distributed-Tests',
	#tag : 'Collections'
}

{ #category : 'accessing' }
DsCollectionTest class >> resources [

	^ { DsPoolResource }
]

{ #category : 'helpers' }
DsCollectionTest >> assert: aDistributedCollection hasElements: aCollection [
	"The same elements as many times, in any order."

	self assert: aDistributedCollection asBag equals: aCollection asBag
]

{ #category : 'helpers' }
DsCollectionTest >> numbers [

	^ pool partition: (1 to: 100)
]

{ #category : 'helpers' }
DsCollectionTest >> pairs [
	"Keys from 0 to 6."

	^ self numbers collect: [ :each | each \\ 7 -> each ]
]

{ #category : 'running' }
DsCollectionTest >> setUp [

	super setUp.
	pool := DsPoolResource current pool
]

{ #category : 'tests - steps' }
DsCollectionTest >> testBlockThatCannotBeSentIsRefusedWhereItIsGiven [

	self should: [ self numbers collect: [ :each | self ] ] raise: DsNotSendable
]

{ #category : 'tests - by key' }
DsCollectionTest >> testCogroup [

	| groups |
	groups := ((pool partition: {
			            (1 -> #a).
			            (1 -> #b).
			            (2 -> #c) }) cogroup: (pool partition: {
				            (1 -> #x).
				            (3 -> #y) })) asDictionary.
	self assertCollection: (groups at: 1) first hasSameElements: #( a b ).
	self assert: (groups at: 1) second equals: #( x ).
	self assert: (groups at: 2) equals: #( #( c ) #(  ) ).
	self assert: (groups at: 3) equals: #( #(  ) #( y ) )
]

{ #category : 'tests - steps' }
DsCollectionTest >> testCollect [

	self assert: (self numbers collect: [ :each | each * 2 ]) asArray equals: ((1 to: 100) collect: [ :each | each * 2 ])
]

{ #category : 'tests - steps' }
DsCollectionTest >> testCollectWithOuterVariable [

	| factor |
	factor := 3.
	self assert: (self numbers collect: [ :each | each * factor ]) sum equals: 15150
]

{ #category : 'tests - steps' }
DsCollectionTest >> testCollectWithSelector [

	self assert: (self numbers collect: #printString) asArray equals: ((1 to: 100) collect: #printString)
]

{ #category : 'tests - results' }
DsCollectionTest >> testConversions [

	self assert: self numbers asOrderedCollection equals: (1 to: 100) asOrderedCollection.
	self assertCollection: self numbers hasSameElements: (1 to: 100).
	self assertCollection: (self pairs reduceByKey: [ :a :b | a max: b ]) asDictionary keys hasSameElements: (0 to: 6)
]

{ #category : 'tests - by key' }
DsCollectionTest >> testDistinct [

	self assert: (pool partition: #( 1 2 1 3 2 1 )) distinct sorted asArray equals: #( 1 2 3 )
]

{ #category : 'tests - sources' }
DsCollectionTest >> testElementsAreCopiedWhenPartitioned [

	| elements all |
	elements := OrderedCollection withAll: #( 1 2 3 ).
	all := pool partition: elements.
	elements add: 4.
	self assert: all asArray equals: #( 1 2 3 )
]

{ #category : 'tests - jobs' }
DsCollectionTest >> testErrorAfterAnExchange [

	self should: [ ((self pairs reduceByKey: [ :a :b | a + b ]) collect: [ :each | each foo ]) asArray ] raise: DsRemoteError
]

{ #category : 'tests - jobs' }
DsCollectionTest >> testErrorInABlock [

	| error |
	error := [
		         (self numbers collect: [ :each | 1 / (each - 50) ]) asArray.
		         nil ]
		         on: DsRemoteError
		         do: [ :signaled | signaled ].
	self assert: error remoteClassName equals: #ZeroDivide.
	self assert: self numbers sum equals: 5050
]

{ #category : 'tests - jobs' }
DsCollectionTest >> testErrorInASortBlockThatChoosesTheRanges [
	"The ranges of a sort are chosen in this image. The error there is that of the user, and the job is closed."

	| sorted stages |
	sorted := (pool partition: #( 1 2 3 4 ) into: 4) sorted: [ :a :b | a foo < b foo ].
	self
		should: [ sorted asArray ]
		raise: Error
		whoseDescriptionIncludes: 'foo'
		description: 'Not the error of the block'.
	self assert: pool newestJob state equals: 'failed'.
	stages := pool newestJob stages.
	self assert: (stages collect: [ :each | each state ] as: Array) equals: #( 'done' 'not run' ).
	stages do: [ :each | self assert: each pieces isNil ]
]

{ #category : 'tests - results' }
DsCollectionTest >> testFirst [

	self assert: self numbers first equals: 1.
	self assert: (self numbers first: 3) equals: #( 1 2 3 ).
	self assert: (self numbers first: 0) equals: #(  ).
	self assert: (self numbers first: 1000) size equals: 100.
	self assert: ((self numbers select: [ :each | each > 98 ]) first: 5) equals: #( 99 100 )
]

{ #category : 'tests - results' }
DsCollectionTest >> testFirstComputesNoMoreThanItNeeds [

	| job |
	(self numbers collect: [ :each |
			 each > 50
				 ifTrue: [ Error signal ]
				 ifFalse: [ each ] ]) first: 2.
	job := pool jobs last.
	self assert: job stages last doneCount equals: 1
]

{ #category : 'tests - steps' }
DsCollectionTest >> testFlatCollect [

	self assert: ((pool partition: #( 'a b' '' 'c' )) flatCollect: [ :each | each substrings ]) asArray equals: #( 'a' 'b' 'c' )
]

{ #category : 'tests - by key' }
DsCollectionTest >> testGroupBy [

	| groups |
	groups := (self numbers groupBy: [ :each | each \\ 3 ]) asDictionary.
	self assertCollection: groups keys hasSameElements: #( 0 1 2 ).
	groups keysAndValuesDo: [ :key :values |
		self assert: values sorted equals: ((1 to: 100) select: [ :each | each \\ 3 = key ]) asArray ]
]

{ #category : 'tests - results' }
DsCollectionTest >> testInject [

	self assert: (self numbers inject: 0 into: [ :sum :each | sum + each ] combine: [ :a :b | a + b ]) equals: 5050
]

{ #category : 'tests - by key' }
DsCollectionTest >> testInjectByKey [

	| counts |
	counts := self pairs injectByKey: 0 into: [ :count :each | count + 1 ] combine: [ :a :b | a + b ].
	self assert: counts values asArray sorted equals: #( 14 14 14 14 14 15 15 )
]

{ #category : 'tests - by key' }
DsCollectionTest >> testInjectByKeyBeginsWithACopy [

	| lists |
	lists := self pairs
		         injectByKey: OrderedCollection new
		         into: [ :list :each |
				         list
					         add: each;
					         yourself ]
		         combine: [ :a :b |
				         a
					         addAll: b;
					         yourself ].
	self assert: (lists asDictionary at: 0) sorted asArray equals: (7 to: 98 by: 7) asArray
]

{ #category : 'tests - by key' }
DsCollectionTest >> testJoinWithItself [

	self assert: (self pairs join: self pairs) size equals: 5 * (14 * 14) + (2 * (15 * 15))
]

{ #category : 'tests - by key' }
DsCollectionTest >> testJoins [

	| left right |
	left := pool partition: {
			        (1 -> #a).
			        (1 -> #b).
			        (2 -> #c) }.
	right := pool partition: {
			         (1 -> #x).
			         (3 -> #y) }.
	self assert: (left join: right) hasElements: {
			(1 -> #( a x )).
			(1 -> #( b x )) }.
	self assert: (left leftJoin: right) hasElements: {
			(1 -> #( a x )).
			(1 -> #( b x )).
			(2 -> #( c nil )) }.
	self assert: (left rightJoin: right) hasElements: {
			(1 -> #( a x )).
			(1 -> #( b x )).
			(3 -> #( nil y )) }.
	self assert: (left fullJoin: right) hasElements: {
			(1 -> #( a x )).
			(1 -> #( b x )).
			(2 -> #( c nil )).
			(3 -> #( nil y )) }
]

{ #category : 'tests - by key' }
DsCollectionTest >> testKeysAndValues [

	self assertCollection: self pairs keys distinct hasSameElements: (0 to: 6).
	self assert: self pairs values sum equals: 5050.
	self assert: (self pairs collectValues: [ :each | each * 2 ]) values sum equals: 10100
]

{ #category : 'tests - by key' }
DsCollectionTest >> testKeysThatAreArraysAndStrings [

	| pairs |
	pairs := pool partition: {
			         (#( 1 a ) -> 1).
			         ({ 1. #a } -> 2).
			         ('key' -> 3).
			         ('key' copy -> 4).
			         (nil -> 5).
			         (nil -> 6).
			         ($a -> 7).
			         (true -> 8) }.
	self assert: (pairs reduceByKey: [ :a :b | a + b ]) asDictionary equals: {
			(#( 1 a ) -> 3).
			('key' -> 7).
			(nil -> 11).
			($a -> 7).
			(true -> 8) } asDictionary
]

{ #category : 'tests - jobs' }
DsCollectionTest >> testNoFileIsLeft [

	self pairs sorted size.
	self should: [ ((self pairs reduceByKey: [ :a :b | a + b ]) collect: [ :each | each foo ]) asArray ] raise: DsRemoteError.
	self assertEmpty:
		((pool directory children select: [ :each | each basename beginsWith: 'job' ]) flatCollect: [ :each | each files ])
]

{ #category : 'tests - jobs' }
DsCollectionTest >> testNothingRunsBeforeAResultIsAsked [

	| before |
	before := pool jobs size.
	self numbers collect: [ :each | Error signal ].
	self assert: pool jobs size equals: before
]

{ #category : 'tests - steps' }
DsCollectionTest >> testOtherPoolIsRefused [

	self should: [ self numbers , (DsPool new partition: #( 1 )) ] raise: DsError
]

{ #category : 'tests - sources' }
DsCollectionTest >> testPartitionArray [

	self assert: (pool partition: #( 3 1 2 )) asArray equals: #( 3 1 2 )
]

{ #category : 'tests - sources' }
DsCollectionTest >> testPartitionInterval [

	self assert: (pool partition: (10 to: 1 by: -3)) asArray equals: #( 10 7 4 1 )
]

{ #category : 'tests - sources' }
DsCollectionTest >> testPartitionIntervalOfFloats [
	"The step is rounded: a piece must not be computed from its own first and last element."

	{
		(0 to: 1 by: 0.1).
		(0 to: 100 by: 0.1).
		(1 to: 0 by: -0.1).
		(0.1 to: 5).
		(0 to: 1 by: 1 / 10) } do: [ :each | self assert: (pool partition: each) asArray equals: each asArray ]
]

{ #category : 'tests - sources' }
DsCollectionTest >> testPartitionInto [

	self
		assert: ((pool partition: (1 to: 10) into: 4) collectPartitions: [ :all | { all asArray } ]) asArray
		equals: #( #( 1 2 ) #( 3 4 5 ) #( 6 7 ) #( 8 9 10 ) )
]

{ #category : 'tests - sources' }
DsCollectionTest >> testPartitionNothing [

	self assertEmpty: (pool partition: #(  )) asArray.
	self assertEmpty: (pool partition: (1 to: 0)) asArray
]

{ #category : 'tests - sources' }
DsCollectionTest >> testPartitionSet [

	self assertCollection: (pool partition: #( 1 2 3 ) asSet) hasSameElements: #( 1 2 3 )
]

{ #category : 'tests - jobs' }
DsCollectionTest >> testPlan [

	self
		assert: ((self numbers collect: [ :each | each \\ 7 -> each ]) reduceByKey: [ :a :b | a + b ]) plan withUnixLineEndings
		equals: 'Stage 1, 6 tasks
	Interval of 100 elements
	collect: [ :each | each \\ 7 -> each ]
	combine, write by hash of the key in 6 partitions

Stage 2, 6 tasks, after stage 1
	reduceByKey: [ :a :b | a + b ]
	send the elements
' withUnixLineEndings
]

{ #category : 'tests - results' }
DsCollectionTest >> testReduce [

	self assert: (self numbers reduce: [ :a :b | a max: b ]) equals: 100.
	self assert: self numbers min equals: 1.
	self assert: self numbers max equals: 100
]

{ #category : 'tests - by key' }
DsCollectionTest >> testReduceByKey [

	self
		assert: (self pairs reduceByKey: [ :a :b | a + b ]) asDictionary
		equals: ((0 to: 6) collect: [ :key | key -> ((1 to: 100) select: [ :each | each \\ 7 = key ]) sum ]) asDictionary
]

{ #category : 'tests - results' }
DsCollectionTest >> testReduceOfNothing [

	| nothing |
	nothing := self numbers select: [ :each | each > 100 ].
	self should: [ nothing reduce: [ :a :b | a + b ] ] raise: CollectionIsEmpty.
	self assert: (nothing reduce: [ :a :b | a + b ] ifEmpty: [ #none ]) equals: #none.
	self assert: nothing sum equals: 0.
	self assertEmpty: nothing.
	self should: [ nothing first ] raise: CollectionIsEmpty
]

{ #category : 'tests - steps' }
DsCollectionTest >> testSelectAndReject [

	self assert: (self numbers select: [ :each | each even ]) asArray equals: (2 to: 100 by: 2) asArray.
	self assert: (self numbers reject: [ :each | each even ]) asArray equals: (1 to: 99 by: 2) asArray
]

{ #category : 'tests - jobs' }
DsCollectionTest >> testSeveralJobsAtOnce [
	"An error in one of the processes is among the results, so that the test shows it."

	| results done |
	results := Array new: 4.
	done := Semaphore new.
	1 to: 4 do: [ :index |
			[
				results at: index put: ([ (self pairs reduceByKey: [ :a :b | a + b ]) values sum ]
						 on: Error
						 do: [ :error | error description ]).
				done signal ] fork ].
	4 timesRepeat: [ self deny: (done waitTimeoutMilliseconds: 30000) description: 'a job did not end' ].
	self assert: results equals: #( 5050 5050 5050 5050 )
]

{ #category : 'tests - results' }
DsCollectionTest >> testSizeAndCount [

	self assert: self numbers size equals: 100.
	self assert: (self numbers count: [ :each | each > 90 ]) equals: 10
]

{ #category : 'tests - sorting' }
DsCollectionTest >> testSorted [

	| shuffled |
	shuffled := (1 to: 1000) asArray shuffleBy: (Random seed: 1).
	self assert: (pool partition: shuffled) sorted asArray equals: (1 to: 1000) asArray.
	self assert: ((pool partition: shuffled) sorted: [ :a :b | a >= b ]) asArray equals: (1000 to: 1 by: -1) asArray
]

{ #category : 'tests - sorting' }
DsCollectionTest >> testSortedByFunction [

	self assert: ((pool partition: #( 'ccc' 'a' 'bb' )) sorted: #size descending) asArray equals: #( 'ccc' 'bb' 'a' ).
	self assert: ((pool partition: #( 'ccc' 'a' 'bb' )) sorted: #size) asArray equals: #( 'a' 'bb' 'ccc' )
]

{ #category : 'tests - steps' }
DsCollectionTest >> testStepsAfterCollectPartitions [

	self
		assert: (((pool partition: (1 to: 10) into: 2) collectPartitions: [ :all |
					  {
						  all sum.
						  all size } ]) collect: [ :each | each + 1 ]) asArray
		equals: #( 16 6 41 6 )
]

{ #category : 'tests - sorting' }
DsCollectionTest >> testStepsAfterSortKeepTheOrder [

	self
		assert: (((self numbers sorted: [ :a :b | a >= b ]) select: [ :each | each even ]) collect: [ :each | each // 2 ]) asArray
		equals: (50 to: 1 by: -1) asArray
]

{ #category : 'tests - results' }
DsCollectionTest >> testSum [

	self assert: self numbers sum equals: 5050.
	self assert: (self numbers sum: [ :each | each * 2 ]) equals: 10100
]

{ #category : 'tests - steps' }
DsCollectionTest >> testUnion [

	self assert: (self numbers , (pool partition: #( a b ))) asArray equals: (1 to: 100) asArray , #( a b )
]

{ #category : 'tests - steps' }
DsCollectionTest >> testUnionOfItself [

	| pairs |
	pairs := self pairs reduceByKey: [ :a :b | a + b ].
	self assert: (pairs , pairs) size equals: 14
]
