"
I search for races and deadlocks with Interleavings, which runs each of my blocks again and again and lets its processes take their steps in another order each time. A time limit in a block can then expire at every step.

	DsInterleavingsTest suite run

Each test searches for ten seconds at most, which is some thousand orders. A longer search:

	DsInterleavingsTest seconds: 60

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

{ #category : 'running' }
DsInterleavingsTest >> interleavingExplorer [

	^ super interleavingExplorer
		  timeLimit: self class seconds seconds;
		  yourself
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
