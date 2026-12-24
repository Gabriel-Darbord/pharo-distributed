"
I test collections that keep their partitions. A partition that is computed leaves a file in the directory of marks, so I know how many times that happened.

Each of my tests has a pool of its own: some of them end its workers, and all look at what is left.
"
Class {
	#name : 'DsKeepingTest',
	#superclass : 'TestCase',
	#instVars : [
		'pool',
		'marks'
	],
	#category : 'Distributed-Tests-Collections',
	#package : 'Distributed-Tests',
	#tag : 'Collections'
}

{ #category : 'helpers' }
DsKeepingTest >> computedCount [

	^ marks files size
]

{ #category : 'accessing' }
DsKeepingTest >> defaultTimeLimit [

	^ 90 seconds
]

{ #category : 'helpers' }
DsKeepingTest >> keptDirectories [

	^ pool directory directories select: [ :each | each basename beginsWith: 'kept-' ]
]

{ #category : 'helpers' }
DsKeepingTest >> killWorkerNamed: aName [
	"Answer when the pool knows."

	| worker count |
	count := pool lostWorkers size.
	worker := pool workers detect: [ :each | each name = aName ].
	DsLibC uniqueInstance kill: worker process pid.
	self waitUntil: [ pool lostWorkers size > count ]
]

{ #category : 'helpers' }
DsKeepingTest >> numbers [
	"The numbers up to 100, in 5 partitions. Each time that one is computed it leaves a mark."

	| directory |
	directory := marks.
	^ (pool partition: (1 to: 100) into: 5) collectPartitions: [ :all |
			  (directory / UUID new asString) ensureCreateFile.
			  all ]
]

{ #category : 'running' }
DsKeepingTest >> setUp [

	super setUp.
	pool := DsPool new
		        workerCount: 2;
		        memoryLimit: 512 * 1024 * 1024;
		        start;
		        yourself.
	pool waitForWorkers: 2 within: 60 seconds.
	marks := pool directory / 'marks'.
	marks ensureCreateDirectory
]

{ #category : 'running' }
DsKeepingTest >> tearDown [

	pool ifNotNil: [ pool stop ].
	super tearDown
]

{ #category : 'tests' }
DsKeepingTest >> testBusyWorkerIsNotWaitedForLong [
	"Its partitions are read by the other one, from its memory."

	| kept busy names |
	kept := self numbers keep.
	kept sum.
	self assert: (kept kept records collect: [ :each | each holders ] as: Set) size equals: 2.
	busy := pool submit: [ 1 hour wait ].
	self assert: kept sum equals: 5050.
	self deny: busy isDone.
	names := pool newestJob stages last tasks flatCollect: [ :each | each workerNames ].
	self assert: names asSet size equals: 1.
	self assert: self computedCount equals: 5.
	busy cancel
]

{ #category : 'tests' }
DsKeepingTest >> testChangedElementsDoNotChangeWhatIsKept [

	| kept changed |
	kept := (self numbers collect: [ :each | { each } ]) keep.
	changed := kept collect: [ :each |
			           each at: 1 put: 0.
			           each first ].
	3 timesRepeat: [
			self assert: changed sum equals: 0.
			self assert: (kept sum: [ :each | each first ]) equals: 5050 ]
]

{ #category : 'tests' }
DsKeepingTest >> testDropLeavesNothing [

	| kept |
	pool keptMemory: 0.
	kept := self numbers keep.
	kept sum.
	kept drop.
	self deny: kept isKept.
	self waitUntil: [ self keptDirectories isEmpty and: [ pool kept isEmpty ] ].
	self assert: kept sum equals: 5050.
	self assert: self computedCount equals: 10.
	self assertEmpty: self keptDirectories
]

{ #category : 'tests' }
DsKeepingTest >> testDropWhenNobodyHoldsTheCollection [

	| kept |
	pool keptMemory: 0.
	kept := self numbers keep.
	kept sum.
	self assert: self keptDirectories size equals: 1.
	kept := nil.
	self waitUntil: [
			Smalltalk garbageCollect.
			pool kept isEmpty and: [ self keptDirectories isEmpty ] ]
]

{ #category : 'tests - playground' }
DsKeepingTest >> testExampleInAPlayground [
	"The one of the documentation: nobody declares its variables, and one of them is the pool."

	| playground file |
	file := pool directory / 'points.csv'.
	file writeStreamDo: [ :stream |
			#( '1,2' '-3,4' '5,6' ) do: [ :each |
					stream
						nextPutAll: each;
						lf ] ].
	playground := DsTestPlayground new.
	(playground bindingOf: 'pool') value: pool.
	(playground bindingOf: 'file') value: file.
	self assert: (playground evaluate: '(pool submit: [ 5 factorial ]) value') equals: 120.
	playground evaluate: 'points := ((pool csv: file) collect: [ :row | row collect: [ :each | each asNumber ] ]) keep'.
	self assert: (playground evaluate: 'points size') equals: 3.
	self assert: (playground evaluate: 'points count: [ :each | each first > 0 ]') equals: 2.
	playground evaluate: 'points drop'
]

{ #category : 'tests' }
DsKeepingTest >> testFewerPartitionsOfWhatIsKept [

	| kept fewer |
	kept := self numbers keep.
	fewer := kept inPartitions: 2.
	2 timesRepeat: [ self assert: fewer asArray equals: (1 to: 100) asArray ].
	self assert: self computedCount equals: 5.
	self killWorkerNamed: kept kept records first holders first name.
	self assert: fewer asArray equals: (1 to: 100) asArray.
	self assert: kept kept records size equals: 5
]

{ #category : 'tests' }
DsKeepingTest >> testFirstAsksForNoMore [
	"The elements after the first one may be the ones that fail."

	| quotients |
	quotients := (pool partition: #( 2 0 ) into: 1) collect: [ :each | 10 // each ].
	self assert: quotients first equals: 5.
	self assert: quotients keep first equals: 5.
	self assert: quotients keepInMemory first equals: 5.
	self assert: (quotients keep collect: [ :each | each + 1 ]) keep first equals: 6
]

{ #category : 'tests' }
DsKeepingTest >> testFirstKeepsNoHalfPartition [

	| kept |
	kept := self numbers keep.
	self assert: (kept first: 3) equals: #( 1 2 3 ).
	self assertEmpty: kept kept records.
	self assert: kept sum equals: 5050.
	self assert: (kept first: 3) equals: #( 1 2 3 )
]

{ #category : 'tests' }
DsKeepingTest >> testKeepOfWhatIsKept [

	| inner outer |
	inner := self numbers keep.
	outer := (inner collect: [ :each | each * 2 ]) keep.
	2 timesRepeat: [ self assert: outer sum equals: 10100 ].
	self assert: inner sum equals: 5050.
	self assert: self computedCount equals: 5.
	inner drop.
	self assert: outer sum equals: 10100.
	self assert: self computedCount equals: 5.
	self killWorkerNamed: outer kept records first holders first name.
	self assert: outer sum equals: 10100
]

{ #category : 'tests' }
DsKeepingTest >> testKilledWorkerLeavesNoFileOfADroppedCollection [
	"A worker that is killed after it wrote such a file can neither remove it nor tell of it."

	| saved left |
	saved := (pool partition: (1 to: 100) into: 4) saved.
	left := pool directory / 'kept-0' / '1-1-1'.
	left ensureCreateFile.
	self killWorkerNamed: pool workers first name.
	self waitUntil: [ left parent exists not ].
	self assert: self keptDirectories size equals: 1.
	self assert: saved sum equals: 5050
]

{ #category : 'tests' }
DsKeepingTest >> testKilledWorkerWhileACollectionIsSaved [
	"The files that are there already belong to a collection that is not finished."

	| result job |
	job := [
		       result := ((pool partition: (1 to: 40) into: 8) collect: [ :each |
				                  50 milliSeconds wait.
				                  each ]) saved sum ] fork.
	self waitUntil: [ pool kept isNotEmpty ].
	self killWorkerNamed: pool workers first name.
	self waitUntil: [ job isTerminated ].
	self assert: result equals: 820
]

{ #category : 'tests' }
DsKeepingTest >> testLaterJobsDoNotComputeAgain [

	| kept |
	kept := self numbers keep.
	self assert: kept isKept.
	self assert: self computedCount equals: 0.
	3 timesRepeat: [ self assert: kept sum equals: 5050 ].
	self assert: (kept collect: [ :each | each * 2 ]) sum equals: 10100.
	self assert: kept asArray equals: (1 to: 100) asArray.
	self assert: self computedCount equals: 5.
	self assert: (kept kept records collect: [ :each | each uses ]) equals: #( 4 4 4 4 4 ).
	self assert: (kept kept records collect: [ :each | each rows ]) equals: #( 20 20 20 20 20 ).
	self assertEmpty: self keptDirectories
]

{ #category : 'tests' }
DsKeepingTest >> testLessMemoryWhileItRuns [
	"What has no room any more leaves the memory at once."

	| onDisk again |
	onDisk := self numbers keep.
	again := self numbers keepInMemory.
	self assert: onDisk sum equals: 5050.
	self assert: again sum equals: 5050.
	self assert: self computedCount equals: 10.
	pool keptMemory: 0.
	self waitUntil: [ onDisk kept memoryBytes = 0 and: [ again kept records isEmpty ] ].
	self assert: onDisk kept records size equals: 5.
	self assert: onDisk sum equals: 5050.
	self assert: self computedCount equals: 10.
	self assert: again sum equals: 5050.
	self assert: self computedCount equals: 15.
	pool keptMemory: nil.
	2 timesRepeat: [ self assert: again sum equals: 5050 ].
	self assert: self computedCount equals: 20
]

{ #category : 'tests - saved' }
DsKeepingTest >> testLongHistory [
	"Each round is made from the one before. Without a cut, the last round would know all the others."

	| pairs |
	pairs := (self numbers collect: [ :each | each \\ 10 -> each ]) saved.
	1 to: 30 do: [ :round |
			pairs := (pairs collect: [ :each | each key + 1 \\ 10 -> each value ]) reduceByKey: [ :a :b | a + b ].
			round \\ 10 = 0 ifTrue: [ pairs := pairs saved ] ].
	self assert: pairs values sum equals: 5050.
	self assert: pool newestJob stages size equals: 1.
	self assert: self computedCount equals: 5
]

{ #category : 'tests' }
DsKeepingTest >> testLostFile [

	| kept |
	pool keptMemory: 0.
	kept := self numbers keep.
	kept sum.
	self keptDirectories first files first ensureDelete.
	2 timesRepeat: [ self assert: kept sum equals: 5050 ].
	self assert: self computedCount equals: 6
]

{ #category : 'tests' }
DsKeepingTest >> testLostWorkerLosesOnlyWhatItHad [

	| kept name count |
	kept := self numbers keep.
	kept sum.
	name := kept kept records first holders first name.
	count := kept kept records count: [ :each | each holders first name = name ].
	self killWorkerNamed: name.
	self assert: kept kept records size equals: 5 - count.
	2 timesRepeat: [ self assert: kept asArray equals: (1 to: 100) asArray ].
	self assert: self computedCount equals: 5 + count
]

{ #category : 'tests' }
DsKeepingTest >> testLostWorkerOfAJoinThatMovesNothing [

	| left right joined expected |
	left := ((self numbers collect: [ :each | each \\ 13 -> each ]) partitionedByKey: 4) keep.
	right := ((self numbers collect: [ :each | each \\ 7 -> each ]) partitionedByKey: 4) keepInMemory.
	joined := left join: right.
	expected := joined asBag.
	self assert: joined asBag equals: expected.
	self assert: pool newestJob stages size equals: 1.
	2 timesRepeat: [
			self killWorkerNamed: left kept records first holders first name.
			self assert: joined asBag equals: expected ]
]

{ #category : 'tests' }
DsKeepingTest >> testLostWorkerOfAnExchangeAndASort [
	"A partition that is computed again must hold what it held."

	| sums sorted |
	sums := ((self numbers collect: [ :each | each \\ 13 -> each ]) reduceByKey: [ :a :b | a + b ]) keep.
	sorted := (self numbers sorted: [ :a :b | a > b ]) keepInMemory.
	self assert: sums values sum equals: 5050.
	self assert: sorted asArray equals: (100 to: 1 by: -1) asArray.
	2 timesRepeat: [
			self killWorkerNamed: sorted kept records first holders first name.
			self assert: sums values sum equals: 5050.
			self assert: sums size equals: 13.
			self assert: sorted asArray equals: (100 to: 1 by: -1) asArray ]
]

{ #category : 'tests' }
DsKeepingTest >> testLostWorkerWithFiles [
	"The files of a worker of this machine stay."

	| kept |
	pool keptMemory: 0.
	kept := self numbers keep.
	kept sum.
	pool workers do: [ :each | self killWorkerNamed: each name ].
	self assert: kept sum equals: 5050.
	self assert: self computedCount equals: 5
]

{ #category : 'tests' }
DsKeepingTest >> testNewCodeComputesAgain [

	| kept |
	self class compile: 'answerForAWorker ^ 1' classified: 'generated'.
	[
		kept := ((pool partition: (1 to: 10) into: 5) collect: [ :each | DsKeepingTest new answerForAWorker ]) keep.
		2 timesRepeat: [ self assert: kept sum equals: 10 ].
		self class compile: 'answerForAWorker ^ 2' classified: 'generated'.
		2 timesRepeat: [ self assert: kept sum equals: 20 ] ] ensure: [ self class removeSelector: #answerForAWorker ]
]

{ #category : 'tests' }
DsKeepingTest >> testNoRoomGoesToFiles [

	| kept |
	pool keptMemory: 0.
	kept := self numbers keep.
	2 timesRepeat: [ self assert: kept asArray equals: (1 to: 100) asArray ].
	self assert: self computedCount equals: 5.
	self assert: kept kept memoryBytes equals: 0.
	self assert: kept kept diskBytes > 0.
	self assert: self keptDirectories size equals: 1
]

{ #category : 'tests' }
DsKeepingTest >> testNoRoomIsComputedAgain [

	| kept |
	pool keptMemory: 0.
	kept := self numbers keepInMemory.
	2 timesRepeat: [ self assert: kept asArray equals: (1 to: 100) asArray ].
	self assert: self computedCount equals: 10.
	self assertEmpty: kept kept records.
	self assertEmpty: self keptDirectories
]

{ #category : 'tests' }
DsKeepingTest >> testNotAskedToKeep [

	self deny: self numbers isKept.
	self
		should: [ self numbers drop ]
		raise: DsError
		whoseDescriptionIncludes: '#keep'
		description: 'It says what to do'
]

{ #category : 'tests' }
DsKeepingTest >> testOneFileForAPartition [
	"A job that reads the collection several times finds what its other tasks have written. When two workers wrote the same partition, one file stays."

	| kept twice |
	pool keptMemory: 0.
	kept := self numbers keep.
	twice := kept , kept.
	self assert: (twice , twice , twice) size equals: 600.
	self waitUntil: [ self keptDirectories first files size = 5 ].
	self assert: kept kept diskBytes equals: (self keptDirectories first files inject: 0 into: [ :sum :each | sum + each size ]).
	self assert: (twice , twice , twice) sum equals: 30300.
	self assert: self keptDirectories first files size equals: 5
]

{ #category : 'tests' }
DsKeepingTest >> testPoolThatStartsAgain [

	| kept |
	kept := (pool partition: (1 to: 100)) keep.
	kept sum.
	pool stop.
	self deny: pool directory exists.
	self assertEmpty: kept kept records.
	pool start.
	2 timesRepeat: [ self assert: kept sum equals: 5050 ].
	self assert: kept kept uses > 0
]

{ #category : 'tests' }
DsKeepingTest >> testRoomForSome [
	"What several collections keep pushes each other out of the memory, all the time."

	| all |
	pool keptMemory: 300.
	all := (1 to: 4) collect: [ :factor |
			       | products |
			       products := self numbers collect: [ :each | each * factor ].
			       factor odd
				       ifTrue: [ products keep ]
				       ifFalse: [ products keepInMemory ] ].
	5 timesRepeat: [ all doWithIndex: [ :each :factor | self assert: each sum equals: 5050 * factor ] ].
	self assert: self computedCount > 20
]

{ #category : 'tests - saved' }
DsKeepingTest >> testSaved [

	| saved |
	saved := self numbers saved.
	self assert: self computedCount equals: 5.
	2 timesRepeat: [ self assert: saved asArray equals: (1 to: 100) asArray ].
	self assert: pool newestJob stages size equals: 1.
	self assert: saved partitionCount equals: 5.
	self assert: saved kept diskBytes > 0.
	self assert: self computedCount equals: 5.
	self assert: self keptDirectories size equals: 1
]

{ #category : 'tests - saved' }
DsKeepingTest >> testSavedAndNewCode [
	"The pairs lie where the old code put them. What needs the pairs of a key together cuts them again."

	| cut saved kept fresh joins |
	self class compile: 'partitionOf: anInteger ^ anInteger' classified: 'generated'.
	[
		cut := [ :key | DsKeepingTest new partitionOf: key ].
		fresh := (self numbers collect: [ :each | each -> each ]) partitionedByKey: cut into: 4.
		saved := fresh saved.
		kept := saved keep.
		self assert: (saved join: fresh) size equals: 100.
		self assert: pool newestJob stages size equals: 2.
		joins := {
			         (saved join: fresh).
			         (fresh join: saved).
			         (kept join: fresh).
			         ((saved reduceByKey: [ :a :b | a + b ]) join: fresh).
			         (saved partitionedByKey join: fresh) }.
		self class compile: 'partitionOf: anInteger ^ anInteger + 1' classified: 'generated'.
		joins do: [ :each | self assert: each size equals: 100 ].
		self assert: (saved join: fresh) size equals: 100.
		self assert: (saved saved join: fresh) size equals: 100.
		self assert: ((saved partitionedByKey: cut into: 4) saved join: fresh) size equals: 100.
		self assert: (saved groupByKey join: fresh) size equals: 100.
		self assert: saved values sum equals: 5050 ] ensure: [ self class removeSelector: #partitionOf: ]
]

{ #category : 'tests - saved' }
DsKeepingTest >> testSavedDoesNotHoldWhatWasBefore [
	"The method that holds the collection before is the context of the block that cuts it."

	| step pairs |
	step := [ :factor :old | (old partitionedByKey: [ :key | key * factor ] into: 2) saved ].
	pairs := self numbers collect: [ :each | each \\ 13 -> each ].
	5 timesRepeat: [ pairs := step value: 3 value: pairs ].
	self waitUntil: [
			Smalltalk garbageCollect.
			pool kept size = 1 and: [ self keptDirectories size = 1 ] ].
	self assert: pairs values sum equals: 5050
]

{ #category : 'tests - saved' }
DsKeepingTest >> testSavedFileThatIsGone [

	| saved |
	saved := self numbers saved.
	self keptDirectories first files first ensureDelete.
	self
		should: [ saved sum ]
		raise: DsError
		whoseDescriptionIncludes: 'are gone'
		description: 'It says why'
]

{ #category : 'tests - saved' }
DsKeepingTest >> testSavedGoesWhenNobodyHoldsIt [

	| sum |
	sum := (self numbers saved collect: [ :each | each * 2 ]) sum.
	self assert: sum equals: 10100.
	self waitUntil: [
			Smalltalk garbageCollect.
			pool kept isEmpty and: [ self keptDirectories isEmpty ] ]
]

{ #category : 'tests - saved' }
DsKeepingTest >> testSavedGoesWithThePool [

	| saved |
	saved := self numbers saved.
	pool stop.
	self deny: pool directory exists.
	pool start.
	self
		should: [ saved sum ]
		raise: DsError
		whoseDescriptionIncludes: 'are gone'
		description: 'It says why'
]

{ #category : 'tests - saved' }
DsKeepingTest >> testSavedIsNotGoneWhenOtherFilesAre [
	"What other machines lose has nothing to do with it. A read that fails now and then is tried again."

	| saved storage |
	saved := self numbers saved.
	storage := saved kept records first part storage.
	100 timesRepeat: [ saved kept forgetStorage: 'another machine' path: nil ].
	10 timesRepeat: [ saved kept forgetStorage: storage path: nil ].
	self assert: saved sum equals: 5050.
	20 timesRepeat: [ saved kept forgetStorage: storage path: nil ].
	self
		should: [ saved sum ]
		raise: DsError
		whoseDescriptionIncludes: 'cannot read them'
		description: 'It says why'
]

{ #category : 'tests - saved' }
DsKeepingTest >> testSavedKeepsTheCut [

	| saved |
	saved := ((self numbers collect: [ :each | each \\ 13 -> each ]) partitionedByKey: 20) saved.
	self assert: saved partitionCount equals: 20.
	self assert: (saved reduceByKey: [ :a :b | a + b ]) values sum equals: 5050.
	self assert: pool newestJob stages size equals: 1
]

{ #category : 'tests - saved' }
DsKeepingTest >> testSavedOfASort [
	"It may have fewer partitions than it said."

	| saved |
	saved := (self numbers sorted: [ :a :b | a > b ]) saved.
	self assert: saved asArray equals: (100 to: 1 by: -1) asArray.
	self assert: (saved first: 3) equals: #( 100 99 98 )
]

{ #category : 'tests - saved' }
DsKeepingTest >> testSavedOfNothing [

	| saved |
	saved := (self numbers select: [ :each | each > 1000 ]) saved.
	self assertEmpty: saved asArray.
	self assert: saved partitionCount equals: 5
]

{ #category : 'tests - saved' }
DsKeepingTest >> testSavedStaysWithoutWorkers [

	| saved |
	saved := self numbers saved.
	pool workers do: [ :each | self killWorkerNamed: each name ].
	self assert: saved sum equals: 5050.
	self assert: self computedCount equals: 5
]

{ #category : 'tests - saved' }
DsKeepingTest >> testSavedThatFailsLeavesNothing [

	self should: [ (self numbers collect: [ :each | 1 / (each - 50) ]) saved ] raise: DsRemoteError.
	self waitUntil: [ self keptDirectories isEmpty ].
	self assertEmpty: pool kept
]

{ #category : 'tests - saved' }
DsKeepingTest >> testSavedThatWasDropped [

	| saved |
	saved := self numbers saved.
	saved drop.
	self waitUntil: [ self keptDirectories isEmpty and: [ pool kept isEmpty ] ].
	self deny: saved isKept.
	self
		should: [ saved sum ]
		raise: DsError
		whoseDescriptionIncludes: 'were dropped'
		description: 'It says why'
]

{ #category : 'tests - variables' }
DsKeepingTest >> testSortFunctionWithAVariableThatIsAssigned [
	"The ranges of the partitions were chosen for the old value."

	| sign numbers sorted |
	numbers := (1 to: 10000) asArray.
	{
		[ :each | each * sign ] ascending.
		[ :each | each * sign ] } do: [ :function |
			sign := 1.
			sorted := ((pool partition: numbers into: 4) sorted: function) keepInMemory.
			self assert: sorted asArray equals: numbers.
			sign := -1.
			self killWorkerNamed: sorted kept records first holders first name.
			self assert: sorted asArray equals: numbers ]
]

{ #category : 'tests' }
DsKeepingTest >> testStagesBeforeWhatIsKeptDoNotRun [

	| kept pairs |
	pairs := self numbers collect: [ :each | each \\ 3 -> each ].
	kept := (pairs reduceByKey: [ :a :b | a + b ]) keep.
	self assert: kept asDictionary equals: {
			(0 -> 1683).
			(1 -> 1717).
			(2 -> 1650) } asDictionary.
	self assert: pool newestJob stages size equals: 2.
	self assert: kept values sum equals: 5050.
	self assert: pool newestJob stages size equals: 1.
	self assert: self computedCount equals: 5
]

{ #category : 'tests' }
DsKeepingTest >> testTasksGoWhereTheirDataIs [

	| kept |
	kept := self numbers keep.
	kept sum.
	kept sum.
	self
		assert: (pool newestJob stages last tasks collect: [ :each | each workerNames ] as: Array)
		equals: (kept kept records collect: [ :each | each holders collect: [ :worker | worker name ] ] as: Array)
]

{ #category : 'tests' }
DsKeepingTest >> testUnion [
	"The partitions of both have numbers of their own."

	| one both |
	one := self numbers keep.
	both := (one , (self numbers collect: [ :each | each + 100 ])) keep.
	self assert: one sum equals: 5050.
	2 timesRepeat: [ self assert: both asArray equals: (1 to: 200) asArray ].
	self assert: both kept records size equals: 10.
	self assert: self computedCount equals: 10.
	self killWorkerNamed: both kept records last holders first name.
	self assert: both asArray equals: (1 to: 200) asArray
]

{ #category : 'tests - variables' }
DsKeepingTest >> testVariableThatIsAssignedInEachRound [
	"What a lost worker had is computed again with the value of its round."

	| data next shift round |
	data := (pool partition: (1 to: 1000) into: 4) keep.
	round := 0.
	[ round < 5 ] whileTrue: [
			round := round + 1.
			shift := round * 10.
			next := (data collect: [ :each | each + shift ]) keep.
			next size.
			data drop.
			data := next ].
	self assert: data sum equals: 650500.
	self killWorkerNamed: data kept records first holders first name.
	self assert: data sum equals: 650500
]

{ #category : 'tests - variables' }
DsKeepingTest >> testVariableThatIsAssignedLater [
	"Whether the partitions have room or not."

	#( 0 40000 100000000 ) do: [ :bytes |
			| factor kept |
			pool keptMemory: bytes.
			factor := 1.
			kept := ((pool partition: (1 to: 40000) into: 4) collect: [ :each | each * 0 + factor ]) keepInMemory.
			self assert: kept sum equals: 40000.
			factor := 2.
			self assert: kept sum equals: 40000.
			kept drop ]
]

{ #category : 'helpers' }
DsKeepingTest >> waitUntil: aBlock [

	| end |
	end := Time millisecondClockValue + 60000.
	[ aBlock value ] whileFalse: [
			self assert: Time millisecondClockValue < end description: 'It took too long'.
			20 milliSeconds wait ]
]
