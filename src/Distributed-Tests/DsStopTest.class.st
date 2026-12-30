"
I stop processes in the middle of what they do, by a time limit or for good, and check that the others go on as if nothing had happened.
"
Class {
	#name : 'DsStopTest',
	#superclass : 'TestCase',
	#instVars : [
		'socket',
		'connection',
		'directory'
	],
	#category : 'Distributed-Tests-Processes',
	#package : 'Distributed-Tests',
	#tag : 'Processes'
}

{ #category : 'helpers' }
DsStopTest >> newPool [

	^ DsPool new
		  workerCount: 1;
		  memoryLimit: 512 * 1024 * 1024;
		  storageIn: directory;
		  yourself
]

{ #category : 'running' }
DsStopTest >> setUp [

	super setUp.
	directory := FileLocator temp asFileReference / ('distributed-stop-' , (DsHandshake randomBytes: 6) hex).
	socket := DsSlowSocket new.
	connection := DsConnection new
		              setInput: socket output: socket;
		              yourself
]

{ #category : 'running' }
DsStopTest >> tearDown [

	directory ensureDeleteAll.
	super tearDown
]

{ #category : 'tests - futures' }
DsStopTest >> testActionsOfAFutureRunWhenWhoeverEndsItIsStopped [

	| future leave hasRun |
	future := DsFuture new.
	leave := Semaphore new.
	hasRun := Semaphore new.
	future
		whenDone: [ :ended | leave wait ];
		whenDone: [ :ended | hasRun signal ].
	[ future cancel ] valueWithin: 10 milliSeconds onTimeout: [ ].
	leave signal.
	self deny: (hasRun waitTimeoutSeconds: 5)
]

{ #category : 'tests - futures' }
DsStopTest >> testAllWhoWaitForAFutureWakeWhenOneIsStopped [
	"The first one is awake, but has not run yet."

	| future first hasEnded |
	future := DsFuture new.
	hasEnded := Semaphore new.
	first := [ future wait ] forkAt: Processor activePriority - 1.
	10 milliSeconds wait.
	[
		future wait.
		hasEnded signal ] forkAt: Processor activePriority - 1.
	10 milliSeconds wait.
	future fail: DsCancelled new.
	first terminate.
	self deny: (hasEnded waitTimeoutSeconds: 5).
	self assert: (future waitAtMost: 1 second)
]

{ #category : 'tests - futures' }
DsStopTest >> testBackgroundBlockThatEndsItsProcessHasAnEnd [

	| future |
	future := DsBackground new
		          start: [ Processor activeProcess terminate ] priority: Processor activePriority;
		          yourself.
	self assert: (future waitAtMost: 5 seconds).
	self assert: future error class equals: DsCancelled
]

{ #category : 'tests - futures' }
DsStopTest >> testCancelStopsTheTaskWhenWhoeverCancelsIsStopped [
	"The one that is stopped waits in an action of the future: the pool has not been told yet."

	| future leave pool |
	leave := Semaphore new.
	pool := DsCancelledFutures new.
	future := DsFuture new.
	future
		setPool: pool;
		whenDone: [ :ended | leave wait ].
	[ future cancel ] valueWithin: 10 milliSeconds onTimeout: [ ].
	leave signal.
	self assert: (pool waitFor: future)
]

{ #category : 'tests - kept' }
DsStopTest >> testCancelledTaskGivesBackWhatItReserved [

	| memory store run writer |
	memory := DsSlowMemory new.
	store := DsKeptStore directory: directory holder: #( 'storage' 'worker' ) memory: [ memory ].
	run := DsRun directory: directory memory: DsMemory new.
	run keptStore: store.
	writer := DsKeptWriter
		          step: (DsKeepStep id: 1 offset: 0 goesToDisk: false)
		          index: 1
		          next: [ :each |  ]
		          in: run.
	writer add: 3.
	[
		100 milliSeconds wait.
		memory goOn ] fork.
	[ [ writer flush ] ensure: [ writer close ] ] valueWithin: 20 milliSeconds onTimeout: [ ].
	self assert: store bytes equals: 0
]

{ #category : 'tests - connections' }
DsStopTest >> testConnectionEndsWhenItsReaderIsStoppedInAMessage [
	"The rest of the message would be read as another one. Here it looks like one."

	| hidden |
	hidden := connection headerFor: (DsFrame byteOf: #quit) id: 7 size: 0.
	socket take: 1.
	[ connection send: #result id: 1 bytes: hidden ] forkAt: Processor activePriority + 1.
	[ connection nextFrame ] valueWithin: 20 milliSeconds onTimeout: [ ].
	socket takeAll.
	self should: [ connection nextFrame ] raise: ConnectionClosed
]

{ #category : 'tests - pools' }
DsStopTest >> testFilesGetTheirNamesBeforeTheOthersAreRemoved [
	"Stopped while the files get their names. That goes on, and the end of the job must wait for it."

	| pool target output writer |
	pool := self newPool.
	target := directory / 'lines'.
	output := DsSlowLineOutput directory: target distributedLocation.
	pool start.
	[
		target ensureCreateDirectory.
		writer := [ (DsJob pool: pool node: (pool partition: (1 to: 3) into: 3) node output: output) writeFiles ] forkAt:
			          Processor activePriority - 1.
		[ writer isTerminated or: [ output isNaming ] ] whileFalse: [ 1 milliSecond wait ].
		writer terminate ] ensure: [ pool stop ].
	self
		assertCollection: (target files collect: [ :each | each basename ])
		hasSameElements: #( 'part-00001.txt' 'part-00002.txt' 'part-00003.txt' )
]

{ #category : 'tests - pools' }
DsStopTest >> testFilesOfAStoppedJobGoWhenItsTasksHaveEnded [
	"A task that was cancelled takes a moment to stop, and may write until then."

	| pool files path process end |
	pool := self newPool.
	pool start.
	[
		files := pool directory / 'job-1'.
		path := files fullName.
		process := [
			           ((pool partition: #( 1 )) collect: [ :each |
					            [ 1 minute wait ] ensure: [
							            500 milliSeconds wait.
							            (path asFileReference / 'late') ensureCreateFile ].
					            each ]) asArray ] fork.
		[ pool ask: [ pool runningAttempts isEmpty ] ] whileTrue: [ 10 milliSeconds wait ].
		500 milliSeconds wait.
		process terminate.
		[ pool ask: [ pool runningAttempts isEmpty ] ] whileFalse: [ 10 milliSeconds wait ].
		end := Time millisecondClockValue + 5000.
		[ files exists and: [ Time millisecondClockValue < end ] ] whileTrue: [ 10 milliSeconds wait ].
		self deny: files exists ] ensure: [ pool stop ]
]

{ #category : 'tests - connections' }
DsStopTest >> testMessageIsSentAsAWholeWhenItsSenderIsStopped [

	socket take: 3.
	[ connection send: #result id: 1 bytes: (ByteArray new: 100) ] valueWithin: 10 milliSeconds onTimeout: [ ].
	socket takeAll.
	connection send: #beat id: 2.
	self assert: connection nextFrame bytes size equals: 100.
	self assert: connection nextFrame id equals: 2
]

{ #category : 'tests - connections' }
DsStopTest >> testMessagesAreNotMixedWhenAWaitingSenderIsStopped [
	"The one that was stopped sends nothing."

	socket take: 3.
	[ connection send: #result id: 1 bytes: (ByteArray new: 100) ] forkAt: Processor activePriority + 1.
	[ connection send: #beat id: 2 ] valueWithin: 10 milliSeconds onTimeout: [ ].
	[ connection send: #beat id: 3 ] forkAt: Processor activePriority + 1.
	socket takeAll.
	connection send: #beat id: 4.
	self assert: connection nextFrame bytes size equals: 100.
	self assert: connection nextFrame id equals: 3.
	self assert: connection nextFrame id equals: 4
]

{ #category : 'tests - locks' }
DsStopTest >> testOneProcessUsesOpenSSLAfterATimeLimit [

	| isInside hasMetAnother leave |
	isInside := hasMetAnother := false.
	leave := Semaphore new.
	[
		DsOpenSSL critical: [
				isInside := true.
				leave wait.
				isInside := false ] ] forkAt: Processor activePriority + 1.
	[ DsOpenSSL critical: [ ] ] valueWithin: 10 milliSeconds onTimeout: [ ].
	[ DsOpenSSL critical: [ hasMetAnother := isInside ] ] valueWithin: 10 milliSeconds onTimeout: [ ].
	leave signal.
	self deny: hasMetAnother.
	self deny: (DsOpenSSL critical: [ isInside ])
]

{ #category : 'tests - pools' }
DsStopTest >> testPoolEndsAsAWholeWhenWhoeverStopsItIsStopped [

	| pool processes |
	pool := self newPool.
	pool start.
	self assert: (pool submit: [ 3 + 4 ]) value equals: 7.
	processes := pool workers collect: [ :each | each process ].
	[ pool stop ] valueWithin: 1 milliSecond onTimeout: [ ].
	pool stop.
	self deny: directory hasChildren.
	processes do: [ :each | self deny: each isRunning ]
]

{ #category : 'tests - pools' }
DsStopTest >> testPoolWhoseStartIsStoppedLeavesNothing [

	1 to: 15 do: [ :milliseconds |
			| pool |
			pool := self newPool.
			pool workerCount: 0.
			[ pool start ] valueWithin: milliseconds milliSeconds onTimeout: [ ].
			pool stop ].
	self deny: directory hasChildren
]

{ #category : 'tests - pools' }
DsStopTest >> testStoppedSaveLeavesNothing [
	"All the files are there, and nobody has the new collection yet."

	| pool source process |
	pool := self newPool.
	pool start.
	[
		source := DsStoppingSource label: 'a list' pieces: ((pool partition: (1 to: 100) into: 4) node piecesIn: nil).
		process := [ (DsCollection pool: pool node: source) saved ] fork.
		[ process isTerminated ] whileFalse: [ 10 milliSeconds wait ].
		self assertEmpty: (pool ask: [ pool kept ]).
		self assertEmpty: (pool directory directories select: [ :each | each basename beginsWith: 'kept-' ]) ] ensure: [ pool stop ]
]

{ #category : 'tests - pools' }
DsStopTest >> testStoppedWriterWaitsForItsTasks [
	"A task that was cancelled takes a moment to stop, and may make a file until then."

	| pool target output writer |
	pool := self newPool.
	target := directory / 'lines'.
	output := DsSlowLineOutput directory: target distributedLocation.
	pool start.
	[
		target ensureCreateDirectory.
		writer := [ (DsJob pool: pool node: (pool partition: #( 1 )) node output: output) writeFiles ] fork.
		[ pool ask: [ pool runningAttempts isEmpty ] ] whileTrue: [ 10 milliSeconds wait ].
		writer terminate.
		self assertEmpty: (pool ask: [ pool runningAttempts ]).
		self assertEmpty: target files ] ensure: [ pool stop ]
]

{ #category : 'tests - pools' }
DsStopTest >> testTaskGivenToAPoolThatStopsHasAnEnd [

	| pool task future |
	pool := self newPool.
	pool
		workerCount: 0;
		start.
	task := DsTaskAtTheEnd work: (DsCall function: #factorial arguments: #( 5 )).
	task pool: pool.
	future := pool submitTask: task.
	self assert: (future waitAtMost: 5 seconds).
	self assert: future error class equals: DsCancelled
]

{ #category : 'tests - pools' }
DsStopTest >> testWritesAllLinesOrNoneWhenStopped [
	"Stopped when the first file has its name and the others have not."

	| pool target writer |
	pool := self newPool.
	target := directory / 'lines'.
	pool start.
	writer := [ (pool partition: (1 to: 100) into: 100) writeLinesTo: target ] forkAt: Processor activePriority - 1.
	[
		[ writer isTerminated or: [ target exists and: [ target files anySatisfy: [ :each | each basename beginsWith: 'part-' ] ] ] ]
			whileFalse: [ 1 milliSecond wait ].
		writer terminate ] ensure: [ pool stop ].
	self assert: target files size equals: 100
]
