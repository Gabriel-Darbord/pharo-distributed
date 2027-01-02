"
I search for races and deadlocks with Interleavings, which runs each of my blocks again and again and lets its processes take their steps in another order each time. A time limit in a block can then expire at every step.

	DsInterleavingsTest suite run

Each test searches for ten seconds at most, which is some thousand orders. A longer search:

	DsInterleavingsTest seconds: 60

For a longer search with different process priorities and a higher schedule limit:

	DsInterleavingsTest new longCompletionSearch

Three of my tests search in classes with a fault, DsLosingFuture, DsUnlockedFuture and DsDroppingQueue. They show that the same search in DsFuture and DsQueue would find such a fault.

My package is not in the group 'tests', because it loads another library. The group 'interleavings' has it.
"
Class {
	#name : 'DsInterleavingsTest',
	#superclass : 'TestCase',
	#classInstVars : [
		'seconds'
	],
	#category : 'Distributed-Interleavings-Tests',
	#package : 'Distributed-Interleavings-Tests'
}

{ #category : 'accessing' }
DsInterleavingsTest class >> seconds [
	"How long each test searches at most."

	^ seconds ifNil: [ 10 ]
]

{ #category : 'accessing' }
DsInterleavingsTest class >> seconds: anInteger [

	seconds := anInteger
]

{ #category : 'helpers' }
DsInterleavingsTest >> actionsOf: aFutureClass [
	"Answer a block for a search. Two processes ask for three actions, while one process ends the future well and another one cancels it."

	^ [
		  | future errors addAction values |
		  future := aFutureClass new.
		  errors := (1 to: 3) collect: [ :each | OrderedCollection new ].
		  addAction := [ :index | future whenDone: [ :ended | (errors at: index) add: ended error ] ].
		  values := {
			            [
				            addAction value: 1.
				            addAction value: 2 ].
			            [ addAction value: 3 ].
			            [ future cancel ].
			            [ future succeedWithBytes: #[  ] ] } inParallel.
		  self assert: future hasFailed equals: values last not.
		  errors do: [ :each | self assert: each asArray equals: { future error } ] ]
]

{ #category : 'asserting' }
DsInterleavingsTest >> assertEach: aCollection hasOnly: anObject [
	"Each process and each action got the end of the future once."

	aCollection do: [ :each |
			self assert: each size equals: 1.
			self assert: each first identicalTo: anObject ]
]

{ #category : 'asserting' }
DsInterleavingsTest >> assertSearchFindsTheFaultIn: aBlock [
	"The schedule that the search finds must fail in the same way when it runs again."

	| explorer report |
	explorer := self interleavingExplorer.
	self timeLimit: explorer longestTime.
	report := explorer check: aBlock.
	self assert: report hasFailed description: [ report printString ].
	self assert: report failure kind equals: #assertion.
	self assert: report replay equals: report failure.
	^ report
]

{ #category : 'asserting' }
DsInterleavingsTest >> assertTaken: aCollection whenLimitedCompleted: anInteger [
	"The process with a time limit puts 1 and 2, and has completed so many of these writes. The next one may be there or not. The other process puts 11 and 12."

	| limited |
	self assert: (aCollection select: [ :each | each > 10 ]) asArray equals: #( 11 12 ).
	limited := aCollection select: [ :each | each < 10 ].
	self assert: limited asArray equals: (1 to: limited size) asArray.
	self assert: (limited size between: anInteger and: anInteger + 1) description: [
			'{1} writes were completed, and {2} objects came out' format: {
					anInteger.
					limited size } ]
]

{ #category : 'helpers' }
DsInterleavingsTest >> completionOf: aFutureClass [
	"Answer a block for a search. Two processes wait for a future and two ask for an action, while one cancels it and another one ends it well. The one that ends it has a higher priority than the one that cancels. So it can interrupt that one, and the last #whenDone:, even in a DsUndisturbed, which runs one priority above its caller."

	^ [
		  | future errors done priority won |
		  future := aFutureClass new.
		  errors := (1 to: 4) collect: [ :each | OrderedCollection new ].
		  done := Semaphore new.
		  priority := Processor activePriority.
		  self fork: [ errors first add: future error ] at: priority + 4 thenSignal: done.
		  self fork: [ errors second add: future error ] at: priority + 1 thenSignal: done.
		  self fork: [ future whenDone: [ :ended | errors third add: ended error ] ] at: priority + 3 thenSignal: done.
		  self fork: [ future cancel ] at: priority thenSignal: done.
		  self
			  fork: [
					  1 milliSecond wait.
					  won := future succeedWithBytes: #[  ] ]
			  at: priority + 2
			  thenSignal: done.
		  future whenDone: [ :ended | errors fourth add: ended error ].
		  5 timesRepeat: [ done wait ].
		  self assert: won equals: future hasFailed not.
		  self assertEach: errors hasOnly: future error ]
]

{ #category : 'helpers' }
DsInterleavingsTest >> drainsOf: aQueueClass [
	"Answer a block for a search. Two processes put objects into a queue while a third one takes them, and a time limit can stop the first one."

	^ [
		  | queue completed taken |
		  queue := aQueueClass new.
		  completed := 0.
		  taken := OrderedCollection new.
		  {
			  [
				  self stopSoon: [
						  1 to: 2 do: [ :each |
								  queue nextPut: each.
								  completed := each ] ] ].
			  [
				  queue nextPut: 11.
				  queue nextPut: 12 ].
			  [ 2 timesRepeat: [ taken addAll: queue takeAll ] ] } inParallel.
		  taken addAll: queue takeAll.
		  self assertTaken: taken whenLimitedCompleted: completed ]
]

{ #category : 'helpers' }
DsInterleavingsTest >> fork: aBlock at: aPriority thenSignal: aSemaphore [

	[
		aBlock value.
		aSemaphore signal ] forkAt: aPriority
]

{ #category : 'running' }
DsInterleavingsTest >> interleavingExplorer [

	^ super interleavingExplorer
		  timeLimit: self class seconds seconds;
		  yourself
]

{ #category : 'helpers' }
DsInterleavingsTest >> longCompletionSearch [
	"Answer the report of a search that takes two minutes at most, and tries up to four times as many schedules in each of its two parts as the tests do."

	^ self interleavingExplorer
		  timeLimit: 2 minutes;
		  maxSchedules: 20000;
		  randomSchedules: 20000;
		  check: (self completionOf: DsFuture)
]

{ #category : 'helpers' }
DsInterleavingsTest >> newStoreFor: aMemory [

	^ DsKeptStore directory: FileSystem memory root / 'kept' holder: #( 'storage' 'worker' ) memory: [ aMemory ]
]

{ #category : 'helpers' }
DsInterleavingsTest >> stopSoon: aBlock [
	"Evaluate the block with a time limit that expires at some step, or not at all."

	aBlock valueWithin: 1 milliSecond onTimeout: [ ]
]

{ #category : 'tests - locks' }
DsInterleavingsTest >> testEndBlockRunsOnceWhenTheFirstBlockHasBegun [

	self assertInterleavings: [
			| hasBegun count |
			hasBegun := false.
			count := 0.
			self stopSoon: [
					DsUndisturbed
						evaluate: [
								hasBegun := true.
								Processor yield ]
						thenAlways: [ count := count + 1 ] ].
			self assert: count <= 1.
			hasBegun ifTrue: [ self assert: count equals: 1 ] ]
]

{ #category : 'tests - futures' }
DsInterleavingsTest >> testFutureEndsForAllWhoWait [
	"The other process waits before the future ends, so that the search needs few switches."

	self assertInterleavings: [
			| future ended |
			future := DsFuture new.
			ended := Semaphore new.
			[
				future wait.
				ended signal ] forkAt: Processor activePriority + 1.
			self stopSoon: [ future fail: DsCancelled new ].
			future succeedWithBytes: #[  ].
			ended wait ]
]

{ #category : 'tests - futures' }
DsInterleavingsTest >> testFutureEndsForTheOthersWhenOneWhoWaitsIsStopped [

	self assertInterleavings: [
			| future |
			future := DsFuture new.
			{
				[ self stopSoon: [ future wait ] ].
				[ future wait ].
				[ future succeedWithBytes: #[  ] ] } inParallel.
			self assert: future isDone ]
]

{ #category : 'tests - futures' }
DsInterleavingsTest >> testFutureEvaluatesEachActionOnce [

	self assertInterleavings: [
			| future count |
			future := DsFuture new.
			count := 0.
			{
				[ future whenDone: [ :ended | count := count + 1 ] ].
				[ self stopSoon: [ future cancel ] ].
				[ future succeedWithBytes: #[  ] ] } inParallel.
			self assert: count equals: 1 ]
]

{ #category : 'tests - futures' }
DsInterleavingsTest >> testFutureGivesAllActionsTheSameEnd [

	self assertInterleavings: (self actionsOf: DsFuture)
]

{ #category : 'tests - futures' }
DsInterleavingsTest >> testFutureGivesOneValueToAll [
	"The value is read from its bytes when somebody asks for it. All get the same array, also when one of them is stopped while it reads."

	| bytes |
	bytes := DsSerializer bytesOf: #( 1 2 3 ).
	self assertInterleavings: [
			| future values |
			future := DsFuture new.
			future succeedWithBytes: bytes.
			values := {
				          [ future value ].
				          [ future value ].
				          [ self stopSoon: [ future value ] ] } inParallel.
			self assert: values first equals: #( 1 2 3 ).
			self assert: values second identicalTo: values first ]
]

{ #category : 'tests - futures' }
DsInterleavingsTest >> testFutureGivesWaitersAndActionsTheSameEndAtDifferentPriorities [

	self assertInterleavings: (self completionOf: DsFuture)
]

{ #category : 'tests - locks' }
DsInterleavingsTest >> testLockLetsOneProcessIn [

	self assertInterleavings: [
			| lock count |
			lock := DsLock new.
			count := 0.
			{
				[
					self stopSoon: [
							lock critical: [
									count := count + 1.
									Processor yield.
									self assert: count equals: 1.
									count := count - 1 ] ] ].
				[
					lock critical: [
							count := count + 1.
							Processor yield.
							self assert: count equals: 1.
							count := count - 1 ] ] } inParallel.
			self assert: count equals: 0 ]
]

{ #category : 'tests - pools' }
DsInterleavingsTest >> testPoolAnswersOrSaysThatItStops [

	self assertInterleavings: [
			| pool |
			pool := DsBarePool new.
			pool start.
			{
				[
					[ self assert: (pool ask: [ 3 ]) equals: 3 ]
						on: DsError
						do: [ :error | self deny: pool isRunning ] ].
				[ pool stop ] } inParallel ]
]

{ #category : 'tests - pools' }
DsInterleavingsTest >> testPoolGoesOnWhenWhoeverSubmitsIsStopped [

	self assertInterleavings: [
			| pool |
			pool := DsBarePool new.
			pool start.
			self stopSoon: [ pool submit cancel ].
			self deny: (pool submit
					 wait;
					 hasFailed).
			pool stop ]
]

{ #category : 'tests - pools' }
DsInterleavingsTest >> testPoolStartsAsAWhole [

	self assertInterleavings: [
			| pool hasStarted |
			pool := DsBarePool new.
			hasStarted := false.
			self stopSoon: [
					pool start.
					hasStarted := true ].
			hasStarted ifTrue: [ pool submit wait ].
			pool stop.
			self assert: pool openCount equals: 0 ]
]

{ #category : 'tests - pools' }
DsInterleavingsTest >> testPoolStopsAsAWhole [
	"The second process returns when the pool has ended, also when the first one was stopped meanwhile."

	self assertInterleavings: [
			| pool future |
			pool := DsBarePool new.
			pool start.
			future := pool submit.
			self stopSoon: [ pool stop ].
			pool stop.
			self assert: pool openCount equals: 0.
			self assert: future isDone ]
]

{ #category : 'tests - queue' }
DsInterleavingsTest >> testQueueGivesEachObjectOnceWhenAllAreTaken [

	self assertInterleavings: (self drainsOf: DsQueue)
]

{ #category : 'tests - queue' }
DsInterleavingsTest >> testQueueGoesOnWhenAProcessIsStopped [
	"An AtomicSharedQueue can break here: whoever takes from it then waits for ever."

	self assertInterleavings: [
			| queue |
			queue := DsQueue new.
			self stopSoon: [ queue nextPut: 1 ].
			queue nextPut: 2.
			[ queue next = 2 ] whileFalse.
			self assertEmpty: queue ]
]

{ #category : 'tests - queue' }
DsInterleavingsTest >> testQueueWakesTheProcessThatWaits [
	"An AtomicSharedQueue can lose the signal here."

	self assertInterleavings: [
			| queue |
			queue := DsQueue new.
			{
				[ queue nextPut: 1 ].
				[ queue nextPut: 2 ].
				[ queue next + queue next ] } inParallel.
			self assertEmpty: queue ]
]

{ #category : 'tests - queue' }
DsInterleavingsTest >> testSearchFindsADroppedObject [

	self assertSearchFindsTheFaultIn: (self drainsOf: DsDroppingQueue)
]

{ #category : 'tests - futures' }
DsInterleavingsTest >> testSearchFindsALostAction [

	self assertSearchFindsTheFaultIn: (self actionsOf: DsLosingFuture)
]

{ #category : 'tests - futures' }
DsInterleavingsTest >> testSearchFindsAnUnlockedEnd [

	| report confirmation |
	report := self assertSearchFindsTheFaultIn: (self completionOf: DsUnlockedFuture).
	confirmation := report confirm.
	self assert: confirmation isConfirmed description: [ confirmation printString ].
	self assert: confirmation failure equals: report failure
]

{ #category : 'tests - kept' }
DsInterleavingsTest >> testStoreCountsWhatItHolds [
	"A task keeps a partition and is cancelled at some step, while its collection is dropped."

	self assertInterleavings: [
			| memory store run writer |
			memory := DsShortMemory new.
			store := self newStoreFor: memory.
			store limit: 1000.
			run := DsRun directory: FileSystem memory root / 'run' memory: memory.
			run keptStore: store.
			writer := DsKeptWriter
				          step: (DsKeepStep id: 1 offset: 0 goesToDisk: false)
				          index: 1
				          next: [ :each |  ]
				          in: run.
			{
				[
					[
						self stopSoon: [
								writer keep: #[ 1 2 3 ] rows: 1.
								writer finish ] ] ensure: [ writer close ] ].
				[ store drop: 1 ] } inParallel.
			self assert: (#( 0 3 ) includes: store bytes).
			self assert: (store dataOf: 1 index: 1) isNil equals: store bytes = 0 ]
]

{ #category : 'tests - pools' }
DsInterleavingsTest >> testTaskHasAnEndWhenThePoolStops [

	self assertInterleavings: [
			| pool future |
			pool := DsBarePool new.
			pool start.
			{
				[
					future := [ pool submit ]
						          on: DsError
						          do: [ :error | nil ] ].
				[ pool stop ] } inParallel.
			future ifNotNil: [ future wait ].
			self assert: pool openCount equals: 0 ]
]
