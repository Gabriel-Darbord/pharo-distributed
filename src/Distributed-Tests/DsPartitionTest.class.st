"
I test partitions that the user chooses: how many, and which elements are together. The answers are those of the same work without a choice, and the plan tells whether something moves.
"
Class {
	#name : 'DsPartitionTest',
	#superclass : 'TestCase',
	#instVars : [
		'pool'
	],
	#category : 'Distributed-Tests-Collections',
	#package : 'Distributed-Tests',
	#tag : 'Collections'
}

{ #category : 'accessing' }
DsPartitionTest class >> resources [

	^ { DsPoolResource }
]

{ #category : 'helpers' }
DsPartitionTest >> assertJoinsOf: left with: right stages: anInteger [
	"The answers are those of the same joins where both sides move."

	#( join: leftJoin: rightJoin: fullJoin: ) do: [ :selector |
			| joined |
			joined := left perform: selector with: right.
			self assert: joined asBag equals: (self pairs perform: selector with: self others) asBag.
			self assert: (self stagesOf: joined) equals: anInteger ]
]

{ #category : 'helpers' }
DsPartitionTest >> assertOnePartitionForEachKeyOf: aCollection [

	| keys |
	keys := (self partitionsOf: aCollection keys) flatCollect: [ :each | each asSet asArray ].
	self assert: keys asSet size equals: keys size
]

{ #category : 'accessing' }
DsPartitionTest >> defaultTimeLimit [

	^ 90 seconds
]

{ #category : 'helpers' }
DsPartitionTest >> numbers [

	^ pool partition: (1 to: 100) into: 5
]

{ #category : 'helpers' }
DsPartitionTest >> others [
	"Keys from 0 to 45, some of them twice."

	^ (pool partition: (1 to: 60) into: 4) collect: [ :each | each \\ 23 * 2 -> each printString ]
]

{ #category : 'helpers' }
DsPartitionTest >> pairs [
	"Keys from 0 to 16."

	^ self numbers collect: [ :each | each \\ 17 -> each ]
]

{ #category : 'helpers' }
DsPartitionTest >> partitionsOf: aCollection [

	^ (aCollection collectPartitions: [ :all | { all asArray } ]) asArray
]

{ #category : 'running' }
DsPartitionTest >> setUp [

	super setUp.
	pool := DsPoolResource current pool
]

{ #category : 'helpers' }
DsPartitionTest >> stagesOf: aCollection [
	"In how many stages it is computed: one more than the exchanges."

	aCollection asArray.
	^ pool newestJob stages size
]

{ #category : 'tests - cut' }
DsPartitionTest >> testBlockThatAnswersNoInteger [

	self
		should: [ (self numbers partitionedBy: [ :each | each printString ] into: 4) sum ]
		raise: DsRemoteError
		whoseDescriptionIncludes: 'must answer an integer'
		description: 'It says why'
]

{ #category : 'tests - cut' }
DsPartitionTest >> testByABlock [

	| parts |
	parts := self partitionsOf: (self numbers partitionedBy: [ :each | each // 10 ] into: 4).
	self assert: parts size equals: 4.
	parts doWithIndex: [ :each :index |
		self assert: (each collect: [ :number | number // 10 \\ 4 ] as: Set) equals: { (index - 1) } asSet ]
]

{ #category : 'tests - cut' }
DsPartitionTest >> testByKey [

	| cut |
	cut := self pairs partitionedByKey.
	self assert: cut partitionCount equals: 5.
	self assert: cut asBag equals: self pairs asBag.
	self assertOnePartitionForEachKeyOf: cut.
	self assert: cut partitionedByKey identicalTo: cut.
	self assert: (cut partitionedByKey: 5) node identicalTo: cut node
]

{ #category : 'tests - by key' }
DsPartitionTest >> testByKeyMovesNothingAgain [

	| cut sums |
	sums := (self pairs reduceByKey: [ :a :b | a + b ]) asDictionary.
	cut := self pairs partitionedByKey: 3.
	self assert: (cut reduceByKey: [ :a :b | a + b ]) asDictionary equals: sums.
	self assert: (cut injectByKey: 0 into: [ :sum :each | sum + each ] combine: [ :a :b | a + b ]) asDictionary equals: sums.
	self assert: (cut groupByKey collectValues: [ :all | all sum ]) asDictionary equals: sums.
	self assert: pool newestJob stages size equals: 2.
	self
		assert: ((self pairs reduceByKey: [ :a :b | a + b ]) groupByKey collectValues: [ :all | all first ]) asDictionary
		equals: sums.
	self assert: pool newestJob stages size equals: 2
]

{ #category : 'tests - cut' }
DsPartitionTest >> testByKeyWithABlock [

	| parts |
	parts := self partitionsOf: (self pairs partitionedByKey: [ :key | key // 5 ] into: 4) keys.
	self
		assert: (parts collect: [ :each | each asSet sorted: #yourself ascending ])
		equals: #( #( 0 1 2 3 4 ) #( 5 6 7 8 9 ) #( 10 11 12 13 14 ) #( 15 16 ) )
]

{ #category : 'tests - cut' }
DsPartitionTest >> testEqualCuts [
	"The same place in the code and the same objects, or the same selector."

	| cut |
	cut := [ :divisor :count | DsBlockCut partitions: count block: [ :key | key // divisor ] ].
	self assert: (cut value: 3 value: 4) equals: (cut value: 3 value: 4).
	self assert: (cut value: 3 value: 4) hash equals: (cut value: 3 value: 4) hash.
	self deny: (cut value: 3 value: 4) equals: (cut value: 2 value: 4).
	self deny: (cut value: 3 value: 4) equals: (cut value: 3 value: 5).
	self deny: (cut value: 3 value: 4) equals: (DsBlockCut partitions: 4 block: [ :key | key // 3 ]).
	self deny: (cut value: 3 value: 4) equals: (DsBlockCut partitions: 4 block: #abs).
	self deny: (DsBlockCut partitions: 4 block: #abs) equals: (DsCut partitions: 4).
	self assert: (DsBlockCut partitions: 4 block: #abs) equals: (DsBlockCut partitions: 4 block: #abs)
]

{ #category : 'tests - cut' }
DsPartitionTest >> testEqualCutsOfAVariableThatIsAssigned [
	"The values count that the variables had when the cut was made."

	| width cuts |
	cuts := #( 1 10 1 ) collect: [ :each |
			        width := each.
			        DsBlockCut partitions: 4 block: [ :key | key // width ] ].
	self deny: cuts first equals: cuts second.
	self assert: cuts first equals: cuts third.
	self assert: cuts first hash equals: cuts third hash
]

{ #category : 'tests - count' }
DsPartitionTest >> testFewer [
	"Neighbours are put together."

	| fewer |
	fewer := self numbers inPartitions: 2.
	self assert: fewer partitionCount equals: 2.
	self assert: (self partitionsOf: fewer) equals: {
			(1 to: 40) asArray.
			(41 to: 100) asArray }.
	self assert: pool newestJob stages size equals: 1
]

{ #category : 'tests - count' }
DsPartitionTest >> testFewerCountsRowsOnce [

	(self numbers inPartitions: 1) sum.
	self assert: pool newestJob stages last counters rowsRead equals: 100
]

{ #category : 'tests - count' }
DsPartitionTest >> testFewerOfASort [

	self assert: ((self numbers sorted: [ :a :b | a > b ]) inPartitions: 2) asArray equals: (100 to: 1 by: -1) asArray.
	self assert: ((self numbers collect: [ :each | 1 ]) sorted inPartitions: 3) sum equals: 100
]

{ #category : 'tests - count' }
DsPartitionTest >> testFewerOfAUnion [
	"One task reads pieces of several branches, each with its own steps."

	self
		assert: (self numbers , (self numbers collect: [ :each | each * 2 ]) inPartitions: 3) asArray
		equals: (1 to: 100) asArray , (2 to: 200 by: 2) asArray
]

{ #category : 'tests - count' }
DsPartitionTest >> testFewerOfFewer [

	self assert: (((self numbers inPartitions: 3) collect: [ :each | each + 1 ]) inPartitions: 1) asArray equals: (2 to: 101) asArray
]

{ #category : 'tests - join' }
DsPartitionTest >> testJoinMovesOnlyTheOtherSide [

	| left |
	left := (self pairs partitionedByKey: 4) keep.
	left size.
	self assertJoinsOf: left with: self others stages: 2.
	self assertJoinsOf: left with: (self others partitionedByKey: 3) stages: 3
]

{ #category : 'tests - join' }
DsPartitionTest >> testJoinOfAJoin [

	| left joined |
	left := self pairs partitionedByKey: 4.
	joined := (left join: (self others partitionedByKey: 4)) join: left.
	self assert: joined asBag equals: ((self pairs join: self others) join: self pairs) asBag.
	self assert: (self stagesOf: joined) equals: 3
]

{ #category : 'tests - join' }
DsPartitionTest >> testJoinOfCutsWithAVariableThatIsAssigned [
	"The two were cut with another width, so their pairs have to move."

	| width pairs |
	pairs := (1 to: 100) collect: [ :each | each -> each ].
	#( keep saved yourself ) do: [ :way |
			| parts |
			parts := #( 1 10 ) collect: [ :each |
					         | part |
					         width := each.
					         part := ((pool partition: pairs) partitionedByKey: [ :key | key // width ] into: 4) perform: way.
					         part size.
					         part ].
			self assert: (parts first join: parts second) size equals: 100 ]
]

{ #category : 'tests - join' }
DsPartitionTest >> testJoinOfTwoThatAreCutInTheSameWay [

	self assertJoinsOf: (self pairs partitionedByKey: 4) with: (self others partitionedByKey: 4) stages: 3
]

{ #category : 'tests - join' }
DsPartitionTest >> testJoinOfTwoThatAreCutInTheSameWayAndKept [
	"No stage writes for another one."

	| left right |
	left := (self pairs partitionedByKey: 4) keep.
	right := (self others partitionedByKey: 4) keep.
	left size.
	right size.
	self assertJoinsOf: left with: right stages: 1
]

{ #category : 'tests - join' }
DsPartitionTest >> testJoinWithOtherBlocks [
	"The same count is not the same cut."

	| left right |
	left := (self pairs partitionedByKey: [ :key | key // 3 ] into: 4) keep.
	right := (self others partitionedByKey: [ :key | key ] into: 4) keep.
	left size.
	right size.
	self assertJoinsOf: left with: right stages: 2
]

{ #category : 'tests - join' }
DsPartitionTest >> testJoinWithTheSameBlock [

	| block |
	block := [ :key | key // 3 ].
	self assertJoinsOf: (self pairs partitionedByKey: block into: 4) with: (self others partitionedByKey: block into: 4) stages: 3
]

{ #category : 'tests - join' }
DsPartitionTest >> testJoinWithTheSameBlockOfAPlayground [
	"The block reads a variable that nobody declared."

	| block |
	block := DsTestPlayground new evaluate: 'width := 3. [ :key | key // width ]'.
	self assertJoinsOf: (self pairs partitionedByKey: block into: 4) with: (self others partitionedByKey: block into: 4) stages: 3
]

{ #category : 'tests - join' }
DsPartitionTest >> testJoinWithTheSameCodeAndOtherObjects [
	"The block of a loop is another one in each round."

	| cut |
	cut := [ :pairs :divisor | pairs partitionedByKey: [ :key | key // divisor ] into: 4 ].
	self assertJoinsOf: (cut value: self pairs value: 3) with: (cut value: self others value: 3) stages: 3.
	self assertJoinsOf: (cut value: self pairs value: 3) with: (cut value: self others value: 2) stages: 4
]

{ #category : 'tests - join' }
DsPartitionTest >> testJoinWithTooFewPartitions [
	"What is large and in many partitions is not squeezed in the few of the other side."

	| few |
	few := (self others partitionedByKey: 1) keep.
	few size.
	self assertJoinsOf: self pairs with: few stages: 3.
	self assert: (self pairs join: few) partitionCount equals: 5
]

{ #category : 'tests - count' }
DsPartitionTest >> testMore [
	"The elements of a source are spread evenly."

	| parts |
	parts := self partitionsOf: (self numbers inPartitions: 20).
	self assert: (parts collect: [ :each | each size ] as: Set) equals: #( 5 ) asSet.
	self assert: (parts flatCollect: [ :each | each ]) sorted equals: (1 to: 100) asArray
]

{ #category : 'tests - count' }
DsPartitionTest >> testMoreOfOnePartition [

	self
		assert: ((self partitionsOf: ((pool partition: (1 to: 10) into: 1) inPartitions: 10)) collect: [ :each | each size ])
		equals: (Array new: 10 withAll: 1)
]

{ #category : 'tests - count' }
DsPartitionTest >> testMoreWithoutOrder [
	"The groups come in another order each time that they are made, so their place does not say where they go."

	| sums |
	sums := self pairs reduceByKey: [ :a :b | a + b ].
	self assert: (sums inPartitions: 8) asBag equals: sums asBag.
	self assert: (sums inPartitions: 8) partitionCount equals: 8.
	self assert: ((sums inPartitions: 8) plan includesSubstring: 'spread over 8 partitions')
]

{ #category : 'tests - count' }
DsPartitionTest >> testNoPartitionAtAll [

	{
		[ self numbers inPartitions: 0 ].
		[ self pairs partitionedByKey: 0 ].
		[ self numbers partitionedBy: [ :each | each ] into: 0 ] } do: [ :each |
			self
				should: each
				raise: DsError
				whoseDescriptionIncludes: 'at least one partition'
				description: 'It says why' ]
]

{ #category : 'tests - join' }
DsPartitionTest >> testPlanOfAJoin [
	"What one task does before the join is under it."

	| left right |
	left := (self numbers collect: [ :each | each -> 1 ]) partitionedByKey.
	right := (self numbers collect: [ :each | each -> 2 ]) keep.
	self
		assert: ((left collectValues: [ :value | value * 3 ]) join: right) values plan withUnixLineEndings
		equals: 'Stage 1, 5 tasks
	Interval of 100 elements
	collect: [ :each | each -> 1 ]
	write by hash of the key in 5 partitions

Stage 2, 5 tasks
	Interval of 100 elements
	collect: [ :each | each -> 2 ]
	keep
	write by hash of the key in 5 partitions

Stage 3, 5 tasks, after stages 1 and 2
	join: with partitions that are cut in the same way
		by key
		collectValues: [ :value | value * 3 ]
		by key
	collect: [ :each | each value ]
	send the elements
' withUnixLineEndings
]

{ #category : 'tests - count' }
DsPartitionTest >> testSameCountMovesNothing [

	| numbers |
	numbers := self numbers.
	self assert: (numbers inPartitions: 5) identicalTo: numbers
]

{ #category : 'tests - cut' }
DsPartitionTest >> testStepsThatKeepTheCut [

	| cut |
	cut := self pairs partitionedByKey: 3.
	self
		assert: ((cut select: [ :each | each value even ]) collectValues: [ :value | value + 1 ]) keep node cut
		equals: (DsCut partitions: 3).
	{
		(cut collect: [ :each | each value -> each key ]).
		(cut flatCollect: [ :each | { each } ]).
		(cut , cut).
		(cut sorted: [ :a :b | a key <= b key ]).
		(cut inPartitions: 2) } do: [ :each | self assert: each node cut isNil ]
]
