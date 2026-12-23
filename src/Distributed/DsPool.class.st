"
I am a pool of workers: images that stay alive between tasks, each in its own process of the operating system.

	pool := DsPool workers: 4.
	(pool submit: [ 1000 factorial ]) value.
	(pool submit: [ :a :b | a + b ] withArguments: #( 1 2 )) value.
	pool stop

Before I start, one can choose more:

	pool := DsPool new
		workerCount: 4;
		memoryLimit: 1024 * 1024 * 1024;
		start

A worker runs one task at a time. The others wait here, in the order they came. When a worker is lost, another one takes its place and its task runs again, up to #lossLimit times.

My workers on this machine are copies of this image. When code changes here, I replace them by new copies before the next task.

I end with this image. When it is killed, my workers see it, end themselves and remove my directory.

One process of mine, the dispatcher, changes everything I hold. The others leave it blocks (#dispatch:), so that no lock is needed.
"
Class {
	#name : 'DsPool',
	#superclass : 'Object',
	#instVars : [
		'workerCount',
		'memoryLimit',
		'silenceLimit',
		'lossLimit',
		'imageFile',
		'isRunning',
		'directory',
		'launcher',
		'listeners',
		'events',
		'dispatcher',
		'ticker',
		'workers',
		'waiting',
		'nextId',
		'workerNumber',
		'failedStarts',
		'lastTick',
		'refusals',
		'lostWorkers',
		'poller'
	],
	#classVars : [
		'Running'
	],
	#category : 'Distributed-Pool',
	#package : 'Distributed',
	#tag : 'Pool'
}

{ #category : 'accessing' }
DsPool class >> forgetRunning [
	"In a copy of the image, the pools belong to the image that was copied."

	Running := nil
]

{ #category : 'class initialization' }
DsPool class >> initialize [

	SessionManager default registerUserClassNamed: self name
]

{ #category : 'accessing' }
DsPool class >> running [
	"The pools that run in this image."

	^ Running ifNil: [ Running := OrderedCollection new ]
]

{ #category : 'system startup' }
DsPool class >> shutDown: isQuitting [
	"The workers end with the image. A snapshot of an image that goes on leaves them alone."

	isQuitting ifTrue: [ self running copy do: [ :each | each stop ] ]
]

{ #category : 'system startup' }
DsPool class >> startUp: isStarting [
	"An image that was saved while a pool ran starts without its workers."

	isStarting ifTrue: [
			self running copy do: [ :each | each abandon ].
			self forgetRunning ]
]

{ #category : 'instance creation' }
DsPool class >> workers: anInteger [
	"Answer a pool that runs, with this many workers on this machine."

	^ self new
		  workerCount: anInteger;
		  start;
		  yourself
]

{ #category : 'instance creation' }
DsPool class >> workers: anInteger do: aBlock [
	"Evaluate the block with a pool, which is stopped afterwards. Answer what the block answers."

	| pool |
	pool := self workers: anInteger.
	^ [ aBlock value: pool ] ensure: [ pool stop ]
]

{ #category : 'starting and stopping' }
DsPool >> abandon [
	"The processes of my workers are not mine: I was saved with the image, and it starts again."

	isRunning := false.
	self stopProcesses.
	self failAll: 'The image was started again, and the workers of the pool are gone'.
	workers := OrderedCollection new
]

{ #category : 'private - dispatcher' }
DsPool >> assign [
	"Give the waiting tasks to the idle workers."

	self renewOutdated.
	[ waiting isEmpty ] whileFalse: [
			| worker |
			worker := workers detect: [ :each | each isIdle and: [ each isOutdated not ] ] ifNone: [ ^ self ].
			self give: waiting removeFirst to: worker ]
]

{ #category : 'tasks' }
DsPool >> cancel: aFuture [
	"Stop the attempts of a task whose future has ended."

	self dispatch: [
			waiting removeAllSuchThat: [ :each | each future == aFuture ].
			self runningAttempts do: [ :each | each task future == aFuture ifTrue: [ each stop ] ] ]
]

{ #category : 'private - workers' }
DsPool >> check: aWorker [
	"Look for what no message tells: silence, a task over its limit, a worker that does not stop its task."

	| attempt |
	aWorker isStarting ifTrue: [
			aWorker process isRunning ifFalse: [ ^ self worker: aWorker isLostBecause: 'It ended before it had connected' ].
			aWorker secondsOfSilence > 60 ifTrue: [ self worker: aWorker isLostBecause: 'It did not connect within a minute' ].
			^ self ].
	aWorker secondsOfSilence > silenceLimit asSeconds ifTrue: [
		^ self worker: aWorker isLostBecause: 'It said nothing for ' , silenceLimit humanReadablePrintString ].
	attempt := aWorker attempt ifNil: [ ^ self ].
	attempt isStopped
		ifTrue: [
		attempt secondsSinceStop > 5 ifTrue: [ self worker: aWorker isLostBecause: 'It did not stop a task that was cancelled' ] ]
		ifFalse: [ attempt isTooLong ifTrue: [ self stopTooLong: attempt ] ]
]

{ #category : 'private - code' }
DsPool >> codeChanged: anAnnouncement [
	"The workers were copied before this change. Many changes may come one after the other: only the next task needs new workers."

	imageFile ifNotNil: [ ^ self ].
	self dispatch: [ workers do: [ :each | each isLocal ifTrue: [ each isOutdated: true ] ] ]
]

{ #category : 'private - workers' }
DsPool >> connected: aConnection as: aRole name: aName [

	| worker |
	worker := workers detect: [ :each | each name = aName and: [ each isStarting ] ] ifNone: [
			          aConnection close.
			          ^ self ].
	worker connect: aConnection as: aRole
]

{ #category : 'accessing' }
DsPool >> directory [
	"Where the workers of this machine write. It exists while I run."

	^ directory
]

{ #category : 'private - dispatcher' }
DsPool >> dispatch: aBlock [
	"Have the dispatcher evaluate the block, after those that came before."

	events nextPut: aBlock
]

{ #category : 'private' }
DsPool >> failAll: aString [

	(workers collect: [ :each | each attempt ] thenSelect: [ :each | each isNotNil ]) do: [ :each | waiting add: each task ].
	waiting do: [ :each |
			each future fail: (DsCancelled new
					 messageText: aString;
					 yourself) ].
	waiting := OrderedCollection new
]

{ #category : 'private - workers' }
DsPool >> failToStart [
	"No worker starts: whoever waits must know. The next task tries again."

	failedStarts := 0.
	waiting do: [ :each |
			each future fail: (DsWorkersLost new
					 messageText: 'The workers do not start. The last one: ' , lostWorkers last;
					 yourself) ].
	waiting := OrderedCollection new
]

{ #category : 'private - workers' }
DsPool >> fillWorkers [
	"Start the workers that are missing on this machine."

	workerCount - (workers count: [ :each | each isLocal ]) timesRepeat: [ self startWorker ]
]

{ #category : 'programs' }
DsPool >> forgetProgram: aProgram [

	self dispatch: [ workers do: [ :each | each forgetProgram: aProgram ] ]
]

{ #category : 'private - dispatcher' }
DsPool >> give: aTask to: aWorker [

	| attempt |
	aTask isDone ifTrue: [ ^ self ].
	attempt := DsAttempt id: self newId task: aTask worker: aWorker.
	aTask addAttempt: attempt.
	aWorker run: attempt
]

{ #category : 'private - workers' }
DsPool >> hasFailedToStart [

	^ failedStarts >= (workerCount max: 3)
]

{ #category : 'settings' }
DsPool >> imageFile: aFileReference [
	"Start the workers from this image instead of a copy of the running one. It must have the same code."

	imageFile := aFileReference
]

{ #category : 'initialization' }
DsPool >> initialize [

	super initialize.
	workerCount := 2.
	memoryLimit := 1024 * 1024 * 1024.
	silenceLimit := 20 seconds.
	lossLimit := 3.
	isRunning := false.
	workers := OrderedCollection new.
	waiting := OrderedCollection new.
	listeners := OrderedCollection new.
	lostWorkers := OrderedCollection new.
	nextId := 0.
	workerNumber := 0.
	failedStarts := 0
]

{ #category : 'testing' }
DsPool >> isRunning [

	^ isRunning
]

{ #category : 'settings' }
DsPool >> lossLimit [

	^ lossLimit
]

{ #category : 'settings' }
DsPool >> lossLimit: anInteger [
	"A task whose worker was lost this many times is not tried again."

	lossLimit := anInteger
]

{ #category : 'private - dispatcher' }
DsPool >> lost: anAttempt because: aString [

	| task |
	task := anAttempt task.
	task removeAttempt: anAttempt.
	(task isDone or: [ anAttempt isStopped ]) ifTrue: [ ^ self ].
	task addLoss: aString.
	task losses size >= lossLimit ifTrue: [
			^ task future fail: (DsWorkersLost new
					   messageText: (String streamContents: [ :stream |
									    stream
										    nextPutAll: 'The task ';
										    nextPutAll: task label;
										    nextPutAll: ' lost each of the ';
										    print: task losses size;
										    nextPutAll: ' workers that ran it. It is not tried again.'.
									    task losses do: [ :each |
											    stream
												    cr;
												    nextPutAll: each ] ]);
					   yourself) ].
	task attempts ifEmpty: [ waiting addFirst: task ]
]

{ #category : 'accessing' }
DsPool >> lostWorkers [
	"The text of each loss of a worker: its name, the reason, and the last lines it printed."

	^ lostWorkers copy
]

{ #category : 'settings' }
DsPool >> memoryLimit [

	^ memoryLimit
]

{ #category : 'settings' }
DsPool >> memoryLimit: bytes [
	"The memory that one worker may use, all included. A task that needs more fails. It must hold a copy of this image."

	memoryLimit := bytes
]

{ #category : 'private - dispatcher' }
DsPool >> newId [

	^ nextId := nextId + 1 \\ (1 << 32)
]

{ #category : 'private' }
DsPool >> open [

	| secret |
	secret := DsHandshake newSecret.
	listeners := OrderedCollection with: (DsListener
			              address: #[ 127 0 0 1 ]
			              port: 0
			              secret: secret
			              do: [ :connection :role :name | self dispatch: [ self connected: connection as: role name: name ] ]).
	launcher := DsLauncher
		            directory: directory
		            memory: memoryLimit
		            port: listeners first port
		            secret: secret.
	launcher imageFile: imageFile.
	events := AtomicSharedQueue new.
	lastTick := Time millisecondClockValue.
	isRunning := true.
	dispatcher := [ self runEvents ] forkAt: Processor userInterruptPriority named: 'Dispatcher of a pool'.
	ticker := [ self tickForever ] forkAt: Processor userInterruptPriority named: 'Clock of a pool'.
	poller := DsSocketPoller new.
	poller start.
	self watchCode
]

{ #category : 'accessing' }
DsPool >> port [
	"The port where the workers of this machine connect."

	^ listeners first port
]

{ #category : 'printing' }
DsPool >> printOn: aStream [

	super printOn: aStream.
	aStream
		nextPut: $(;
		print: workers size;
		nextPutAll: ' workers, ';
		nextPutAll: (isRunning
				 ifTrue: [ 'running' ]
				 ifFalse: [ 'stopped' ]);
		nextPut: $)
]

{ #category : 'programs' }
DsPool >> programFor: anObject [
	"Answer the DsProgram of an object that several tasks need."

	| id answered |
	answered := Semaphore new.
	self dispatch: [
			id := self newId.
			answered signal ].
	answered wait.
	^ DsProgram id: id object: anObject
]

{ #category : 'accessing' }
DsPool >> refusals [
	"The text of each connection that was refused."

	^ listeners flatCollect: [ :each | each refusals ]
]

{ #category : 'private - workers' }
DsPool >> rememberLoss: aString [

	lostWorkers size > 100 ifTrue: [ lostWorkers removeFirst ].
	lostWorkers add: aString
]

{ #category : 'private - code' }
DsPool >> renewOutdated [
	"When tasks wait, replace the idle workers that have old code. Those that run a task finish it first."

	| outdated |
	waiting ifEmpty: [ ^ self ].
	outdated := workers select: [ :each | each isOutdated and: [ each isIdle or: [ each isStarting ] ] ].
	outdated ifEmpty: [ ^ self ].
	outdated do: [ :each |
			each quit.
			each giveUp.
			workers remove: each ].
	launcher copyImage.
	self fillWorkers
]

{ #category : 'private - dispatcher' }
DsPool >> runEvents [
	"An error in a block must not end the dispatcher, on which every task depends."

	[
		| event |
		event := events next.
		event
			on: Error
			do: [ :error |
			self rememberLoss: 'Error in the pool: ' , error description , String cr , error signalerContext stackTraceString ] ] repeat
]

{ #category : 'private - dispatcher' }
DsPool >> runningAttempts [

	^ workers collect: [ :each | each attempt ] thenSelect: [ :each | each isNotNil ]
]

{ #category : 'settings' }
DsPool >> silenceLimit [

	^ silenceLimit
]

{ #category : 'settings' }
DsPool >> silenceLimit: aDuration [
	"A worker says each second that it is there. One that says nothing for this long hangs: it is ended, and its task runs elsewhere. A primitive that takes longer looks the same."

	silenceLimit := aDuration
]

{ #category : 'starting and stopping' }
DsPool >> start [

	isRunning ifTrue: [ ^ self ].
	directory := DsPoolDirectory create.
	[ self open ]
		on: Error
		do: [ :error |
				self abandon.
				directory ensureDeleteAll.
				error pass ].
	self class running add: self.
	self dispatch: [ self fillWorkers ]
]

{ #category : 'private - workers' }
DsPool >> startWorker [

	| name |
	workerNumber := workerNumber + 1.
	name := 'worker-' , workerNumber printString.
	workers add: (DsWorkerProxy pool: self name: name process: (launcher startWorker: name))
]

{ #category : 'starting and stopping' }
DsPool >> stop [
	"End the workers, cancel the tasks that have not ended, and remove every file."

	| processes |
	isRunning ifFalse: [ ^ self ].
	isRunning := false.
	self class running remove: self ifAbsent: [ ].
	self stopProcesses.
	workers do: [ :each | each quit ].
	processes := workers collect: [ :each | each process ] thenSelect: [ :each | each isNotNil ].
	self waitForEndOf: processes.
	workers do: [ :each | each giveUp ].
	self waitForEndOf: processes.
	self failAll: 'The pool was stopped'.
	workers := OrderedCollection new.
	directory ensureDeleteAll
]

{ #category : 'private' }
DsPool >> stopProcesses [

	self class codeChangeAnnouncer unsubscribe: self.
	{
		ticker.
		dispatcher } do: [ :each | each ifNotNil: [ each terminate ] ].
	poller ifNotNil: [ poller stop ].
	listeners do: [ :each | each stop ]
]

{ #category : 'private - workers' }
DsPool >> stopTooLong: anAttempt [

	| task |
	task := anAttempt task.
	task future fail: (DsTimeLimitExceeded new
			 messageText: ('The task {1} ran longer than its limit of {2}' format: {
							  task label.
							  task timeLimit humanReadablePrintString });
			 yourself).
	task attempts do: [ :each | each stop ]
]

{ #category : 'tasks' }
DsPool >> submit: aBlockOrSelector [
	"Run a block without arguments in a worker. Answer the DsFuture of its value."

	^ self submit: aBlockOrSelector withArguments: #(  )
]

{ #category : 'tasks' }
DsPool >> submit: aBlockOrSelector with: anObject [

	^ self submit: aBlockOrSelector withArguments: { anObject }
]

{ #category : 'tasks' }
DsPool >> submit: aBlockOrSelector withArguments: aCollection [
	"Run the block with these arguments in a worker, or send the selector to the first of them with the others. Answer the DsFuture of the value. Signal DsNotSendable, here and now, when something cannot be sent."

	^ self submitTask: (DsTask work: (DsCall function: aBlockOrSelector arguments: aCollection))
]

{ #category : 'tasks' }
DsPool >> submitTask: aTask [

	isRunning ifFalse: [ DsError signal: 'The pool does not run. Send it #start' ].
	aTask future setPool: self.
	self dispatch: [
			waiting add: aTask.
			self assign ].
	^ aTask future
]

{ #category : 'private - dispatcher' }
DsPool >> tick [

	| now pause |
	now := Time millisecondClockValue.
	pause := now - lastTick / 1000.0.
	lastTick := now.
	pause > 3 ifTrue: [ workers do: [ :each | each forgive: pause ] ].
	workers copy do: [ :each | self check: each ].
	workers do: [ :each | each send: #beat id: 0 ].
	self fillWorkers.
	self assign
]

{ #category : 'private - dispatcher' }
DsPool >> tickForever [

	[
		500 milliSeconds wait.
		self dispatch: [ self tick ] ] repeat
]

{ #category : 'private' }
DsPool >> waitForEndOf: processes [
	"Wait a second at most."

	| end |
	end := Time millisecondClockValue + 1000.
	[ Time millisecondClockValue < end and: [ processes anySatisfy: [ :each | each isRunning ] ] ] whileTrue: [ 10 milliSeconds wait ]
]

{ #category : 'private - code' }
DsPool >> watchCode [

	self class codeChangeAnnouncer weak when: SystemAnnouncement send: #codeChanged: to: self
]

{ #category : 'private - dispatcher' }
DsPool >> worker: aWorker answered: aFrame [
	"The answer of another attempt than the one that runs is late: nobody waits for it."

	| attempt task |
	attempt := aWorker attempt.
	(attempt isNotNil and: [ attempt id = aFrame id ]) ifFalse: [ ^ self ].
	task := attempt task.
	task removeAttempt: attempt.
	aWorker endAttempt.
	aFrame kind = #result ifTrue: [ task future succeedWithBytes: aFrame bytes ].
	(aFrame kind = #failure and: [ attempt isStopped not ]) ifTrue: [
		task future fail: (DsRemoteError from: aFrame object worker: aWorker name) ].
	task isDone ifTrue: [ task attempts do: [ :each | each stop ] ]
]

{ #category : 'private - workers' }
DsPool >> worker: aWorker isLostBecause: aReason [
	"Another worker takes the place, and the task goes first in the queue, unless it has ended too many workers."

	| attempt words |
	aWorker isGone ifTrue: [ ^ self ].
	attempt := aWorker attempt.
	attempt ifNil: [
			failedStarts := failedStarts + (aWorker isStarting
				                 ifTrue: [ 1 ]
				                 ifFalse: [ 0 ]) ].
	words := aWorker lastWords.
	aWorker giveUp.
	workers remove: aWorker.
	self rememberLoss: (String streamContents: [ :stream |
				 stream
					 nextPutAll: aWorker name;
					 nextPutAll: ': ';
					 nextPutAll: aReason.
				 words ifNotEmpty: [
						 stream
							 cr;
							 nextPutAll: words ] ]).
	attempt ifNotNil: [ self lost: attempt because: lostWorkers last ].
	self hasFailedToStart
		ifTrue: [ self failToStart ]
		ifFalse: [ self fillWorkers ].
	self assign
]

{ #category : 'private - dispatcher' }
DsPool >> worker: aWorker isReady: aDictionary [

	failedStarts := 0.
	aWorker ready: aDictionary
]

{ #category : 'private - dispatcher' }
DsPool >> worker: aWorker sent: aFrame [

	aWorker isGone ifTrue: [ ^ self ].
	aFrame kind = #ready
		ifTrue: [ self worker: aWorker isReady: aFrame object ]
		ifFalse: [ self worker: aWorker answered: aFrame ].
	self assign
]

{ #category : 'settings' }
DsPool >> workerCount [

	^ workerCount
]

{ #category : 'settings' }
DsPool >> workerCount: anInteger [
	"How many workers run on this machine. It may be 0 when workers of other machines join."

	workerCount := anInteger
]

{ #category : 'accessing' }
DsPool >> workers [
	"The workers as they are now."

	^ workers copy
]
