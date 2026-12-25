"
I test the life of a pool: how it starts and ends, what it does with workers that die or hang, and that it leaves nothing behind. Each test has its own pool, because most of them harm it.
"
Class {
	#name : 'DsPoolTest',
	#superclass : 'TestCase',
	#instVars : [
		'pool',
		'noticeAnswer'
	],
	#category : 'Distributed-Tests-Pool',
	#package : 'Distributed-Tests',
	#tag : 'Pool'
}

{ #category : 'helpers' }
DsPoolTest class >> driveIn: aDirectory [
	"Run a pool whose workers are busy, each with a file open in the directory of the pool. Say who they are, and wait to be killed."

	| pool temporary open |
	pool := DsPool workers: 2.
	open := (1 to: 2) collect: [ :each | pool directory / ('open-' , each printString) ].
	open do: [ :file |
			pool submit: [
					| stream |
					stream := file binaryWriteStream.
					1 hour wait.
					stream close ] ].
	[ open allSatisfy: [ :each | each exists ] ] whileFalse: [ 10 milliSeconds wait ].
	aDirectory / 'where' writeStreamDo: [ :stream | stream nextPutAll: pool directory fullName ].
	temporary := aDirectory / 'pids.new'.
	temporary writeStreamDo: [ :stream | pool workers do: [ :each | stream print: each process pid ] separatedBy: [ stream lf ] ].
	temporary renameTo: 'pids'.
	1 hour wait
]

{ #category : 'accessing' }
DsPoolTest >> defaultTimeLimit [

	^ 60 seconds
]

{ #category : 'helpers' }
DsPoolTest >> isRunning: pid [

	^ DsSystem current isRunning: pid
]

{ #category : 'helpers' }
DsPoolTest >> processIds [

	^ pool workers collect: [ :each | each process pid ]
]

{ #category : 'running' }
DsPoolTest >> setUp [

	super setUp.
	pool := DsPool new
		        workerCount: 2;
		        memoryLimit: 512 * 1024 * 1024;
		        yourself
]

{ #category : 'helpers' }
DsPoolTest >> startDriverIn: aDirectory [

	| image |
	image := aDirectory / 'driver.image'.
	(DsImageCopy to: image onStart: [ self class driveIn: aDirectory ]) write.
	^ DsProcess
		  startImage: image
		  memory: 512 * 1024 * 1024
		  arguments: #( 'driver' )
		  log: aDirectory / 'driver.log'
]

{ #category : 'private' }
DsPoolTest >> startup: isImageStarting [

	noticeAnswer := Notification signal: 'A file is missing'
]

{ #category : 'running' }
DsPoolTest >> tearDown [

	pool stop.
	super tearDown
]

{ #category : 'tests' }
DsPoolTest >> testDirectoryIsPrivate [

	pool start.
	self assert: (DsSystem current isPrivate: pool directory)
]

{ #category : 'tests' }
DsPoolTest >> testDirectoryWithSpacesAndLetters [
	"All files of the pool, its image among them, and those that a job writes."

	| parent written |
	parent := FileLocator temp asFileReference / ('distributed test ' , UUID new asString) / 'Été 日本'.
	pool storageIn: parent.
	pool start.
	[
		| sums |
		sums := ((pool partition: (1 to: 100)) collect: [ :each | each \\ 7 -> each ]) reduceByKey: [ :a :b | a + b ].
		self assert: (sums asArray inject: 0 into: [ :sum :each | sum + each value ]) equals: 5050.
		written := (pool partition: #( 'é' )) writeLinesTo: parent / 'où'.
		self assert: (pool linesOf: written) asArray equals: #( 'é' ).
		self assertEmpty: pool lostWorkers.
		pool stop.
		self deny: pool directory exists ] ensure: [
			pool stop.
			parent parent ensureDeleteAll ]
]

{ #category : 'tests' }
DsPoolTest >> testNewDirectoryIsNotAbandoned [
	"The time of a file may be cut to whole seconds, and an image may make its directory at once."

	pool start.
	self deny: (DsPoolDirectory isAbandoned: pool directory).
	self deny: ((DsPoolDirectory abandonedIn: pool directory parent) includes: pool directory)
]

{ #category : 'tests - start' }
DsPoolTest >> testNoticeAtTheStartOfAWorkerIsNoError [
	"I take the place of a part of the system that starts with a worker."

	DsWorkerSession new start: self isImageStarting: true.
	self assert: noticeAnswer
]

{ #category : 'tests' }
DsPoolTest >> testReplacedWorkerHasTheNewCode [
	"A worker that takes the place of a lost one starts after the change: it must not start from the image that was copied before."

	self class compile: 'answerForAWorker ^ 41' classified: 'generated'.
	[
		pool start.
		self assert: ((pool submit: #answerForAWorker with: self class new) valueWithin: 20 seconds) equals: 41.
		self class compile: 'answerForAWorker ^ 42' classified: 'generated'.
		self processIds do: [ :each | DsSystem current kill: each ].
		self waitUntil: [ pool lostWorkers size = 2 ].
		self assert: ((pool submit: #answerForAWorker with: self class new) valueWithin: 20 seconds) equals: 42 ] ensure: [
		self class removeSelector: #answerForAWorker ]
]

{ #category : 'tests' }
DsPoolTest >> testSecretIsNotAnArgument [

	| commands |
	pool start.
	self waitForWorkers.
	self assertEmpty: pool lostWorkers.
	commands := self processIds collect: [ :each | DsSystem current commandOf: each ].
	commands do: [ :each |
			self assert: (each includesSubstring: '--configuration').
			self deny: (each includesSubstring: 'secret') ].
	self assertEmpty: (pool directory files select: [ :each | each extension = 'ston' ])
]

{ #category : 'tests' }
DsPoolTest >> testStartAgain [

	pool start.
	pool stop.
	self should: [ pool submit: [ 1 ] ] raise: DsError.
	pool start.
	self assert: ((pool submit: [ 1 ]) valueWithin: 20 seconds) equals: 1
]

{ #category : 'tests' }
DsPoolTest >> testStopCancelsTheTasks [

	| futures |
	pool start.
	futures := (1 to: 5) collect: [ :each | pool submit: [ 1 hour wait ] ].
	self waitForStates: #busy.
	pool stop.
	futures do: [ :each | self should: [ each valueWithin: 1 second ] raise: DsCancelled ]
]

{ #category : 'tests' }
DsPoolTest >> testStopLeavesNothing [

	| pids directory |
	pool start.
	self waitForWorkers.
	pids := self processIds.
	directory := pool directory.
	self assert: directory exists.
	pool stop.
	self waitUntil: [ pids noneSatisfy: [ :each | self isRunning: each ] ].
	self deny: directory exists.
	self deny: (DsPool running includes: pool)
]

{ #category : 'tests' }
DsPoolTest >> testStopWithAFileOpenInThisImage [
	"As when a process still reads a result."

	| stream |
	pool start.
	stream := (pool directory / 'open') binaryWriteStream.
	[
		pool stop.
		self deny: pool directory exists ] ensure: [ stream close ]
]

{ #category : 'tests - network' }
DsPoolTest >> testStrangerIsRefused [
	"The secret of the stranger is wrong, and what it sent is never read as an object."

	| connection |
	pool start.
	self waitForWorkers.
	connection := DsConnection to: #[ 127 0 0 1 ] port: pool port timeout: 5.
	[ self should: [ (DsHandshake secret: 'this is not the secret') join: connection as: 'send' name: 'worker-1' ] raise: DsRefused ]
		ensure: [ connection close ].
	self waitUntil: [ pool refusals size = 1 ].
	self assert: (pool refusals first includesSubstring: 'does not know the secret').
	self assert: pool workers size equals: 2
]

{ #category : 'tests - losses' }
DsPoolTest >> testTaskOfAKilledWorkerRunsAgain [

	| marks future |
	pool start.
	marks := pool directory / 'marks'.
	marks ensureCreateDirectory.
	future := pool submit: [
			          (marks / DsSystem current processId printString) ensureCreateFile.
			          marks files size = 1 ifTrue: [ 1 hour wait ].
			          #done ].
	self waitUntil: [ marks files isNotEmpty ].
	DsSystem current kill: marks files first basename asInteger.
	self assert: (future valueWithin: 20 seconds) equals: #done.
	self assert: pool lostWorkers size equals: 1.
	self waitForWorkers
]

{ #category : 'tests - losses' }
DsPoolTest >> testTaskThatCannotBeStoppedLosesItsWorker [
	"The block given to ensure: runs when the task is cancelled, and never ends. A task that is cancelled before it has begun stops at once: so wait until it has."

	| mark future |
	mark := FileLocator temp asFileReference / ('distributed-' , UUID new asString).
	pool start.
	[
		future := pool submit: [
				          [
					          mark ensureCreateFile.
					          1 hour wait ] ensure: [ 1 hour wait ] ].
		self waitUntil: [ mark exists ] ] ensure: [ mark ensureDelete ].
	future cancel.
	self waitUntil: [ pool lostWorkers size = 1 ].
	self waitForWorkers
]

{ #category : 'tests - losses' }
DsPoolTest >> testTaskThatEndsEachWorkerStops [

	| error |
	pool start.
	error := [ (pool submit: [ DsSystem current kill: DsSystem current processId ]) valueWithin: 30 seconds ]
		         on: DsError
		         do: [ :each | each ].
	self assert: error class equals: DsWorkersLost.
	self assert: (error messageText includesSubstring: 'lost each of the 3 workers').
	self assert: ((pool submit: [ 1 ]) valueWithin: 20 seconds) equals: 1
]

{ #category : 'tests' }
DsPoolTest >> testWorkerHasTheEnvironmentOfThisImage [
	"So it has the same directory for temporary files."

	| names |
	names := #( 'PATH' 'TMP' 'TEMP' 'TMPDIR' ).
	pool start.
	self
		assert: (pool submit: [ names collect: [ :each | OSEnvironment current at: each ifAbsent: [ 'none' ] ] ]) value
		equals: (names collect: [ :each | OSEnvironment current at: each ifAbsent: [ 'none' ] ]).
	self assert: (pool submit: [ FileLocator temp fullName ]) value equals: FileLocator temp fullName
]

{ #category : 'tests - losses' }
DsPoolTest >> testWorkerThatHangsIsReplaced [
	"A stopped process keeps its connection and says nothing."

	| marks future stopped |
	pool silenceLimit: 2 seconds.
	pool start.
	marks := pool directory / 'marks'.
	marks ensureCreateDirectory.
	future := pool submit: [
			          (marks / DsSystem current processId printString) ensureCreateFile.
			          marks files size = 1 ifTrue: [ 1 hour wait ].
			          #done ].
	self waitUntil: [ marks files isNotEmpty ].
	stopped := marks files first basename asInteger.
	DsSystem current suspend: stopped.
	self assert: (future valueWithin: 20 seconds) equals: #done.
	self waitUntil: [ (self isRunning: stopped) not ]
]

{ #category : 'tests - end of the image' }
DsPoolTest >> testWorkersEndWithAKilledImage [
	"The image of the pool is a copy of this one, which is killed."

	| directory driver pids poolDirectory |
	directory := DsPoolDirectory create.
	[
		driver := self startDriverIn: directory.
		self waitUntil: [ (directory / 'pids') exists ].
		pids := (DsSystem current insist: [ (directory / 'pids') contents ]) lines collect: [ :each | each asInteger ].
		poolDirectory := (directory / 'where') contents asFileReference.
		pids do: [ :each | self assert: (self isRunning: each) ].
		self assert: poolDirectory exists.
		driver kill.
		self waitUntil: [ pids noneSatisfy: [ :each | self isRunning: each ] ].
		self deny: poolDirectory exists ] ensure: [
			driver ifNotNil: [ driver kill ].
			DsSystem current insist: [ directory ensureDeleteAll ] ]
]

{ #category : 'tests - code' }
DsPoolTest >> testWorkersHaveCodeThatWasNeverSaved [

	self class compile: 'answerForAWorker ^ 41' classified: 'generated'.
	[
		pool start.
		self assert: ((pool submit: #answerForAWorker with: self class new) valueWithin: 20 seconds) equals: 41.
		self class compile: 'answerForAWorker ^ 42' classified: 'generated'.
		self assert: ((pool submit: #answerForAWorker with: self class new) valueWithin: 20 seconds) equals: 42 ] ensure: [
		self class removeSelector: #answerForAWorker ]
]

{ #category : 'tests' }
DsPoolTest >> testWorkersNeedNoSourceFiles [
	"Several that create or write them at the same moment fail."

	pool start.
	self waitForWorkers.
	self assertEmpty: pool lostWorkers.
	self assertEmpty: (pool directory files select: [ :each | #( 'changes' 'sources' ) includes: each extension ]).
	self assert: (pool submit: [ (Object >> #yourself) sourceCode includesSubstring: 'yourself' ]) value
]

{ #category : 'tests' }
DsPoolTest >> testWorkersShareNoFilesTheyCreate [
	"Two workers that created the same file or directory at the same moment failed, now and then. So each one only writes files with its own name, and what an image needs next to it is there before they start."

	| names |
	pool start.
	self waitForWorkers.
	names := pool directory entries collect: [ :each | each basename ].
	names := names reject: [ :each | (each beginsWith: 'worker-') or: [ each beginsWith: 'copy-1.' ] ].
	self assertCollection: { PharoFilesOpener default sourcesName asFileReference basename } includesAll: names
]

{ #category : 'helpers' }
DsPoolTest >> waitForStates: aState [

	self waitUntil: [ pool workers size = 2 and: [ pool workers allSatisfy: [ :each | each state = aState ] ] ]
]

{ #category : 'helpers' }
DsPoolTest >> waitForWorkers [

	self waitUntil: [ pool workers size = 2 and: [ pool workers allSatisfy: [ :each | each isIdle ] ] ]
]

{ #category : 'helpers' }
DsPoolTest >> waitUntil: aBlock [

	| end |
	end := Time millisecondClockValue + 30000.
	[ aBlock value ] whileFalse: [
			self assert: Time millisecondClockValue < end description: 'It took too long'.
			10 milliSeconds wait ]
]
