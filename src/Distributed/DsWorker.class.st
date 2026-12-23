"
I am a worker, in its own image. I connect to the pool, say what I am, and run one task at a time until the pool says to stop or is gone. The pool starts me: see DsLauncher for this machine, and `docs/machines.md` for others.

Three processes share the work. One reads what the pool sends, and is free while a task runs, so that the pool can cancel it. One sends a beat each second, with the memory in use, from which the pool knows that I do not hang. One runs the task, with a lower priority than both.

When the pool is gone I end, whatever the task does. If its image has ended too, I remove the directory of the pool.
"
Class {
	#name : 'DsWorker',
	#superclass : 'Object',
	#instVars : [
		'configuration',
		'connection',
		'programs',
		'current',
		'taskProcess',
		'lastHeard',
		'memory'
	],
	#category : 'Distributed-Pool',
	#package : 'Distributed',
	#tag : 'Pool'
}

{ #category : 'accessing' }
DsWorker class >> commandName [
	"The name of the command that makes an image a worker."

	^ 'distributed-worker'
]

{ #category : 'instance creation' }
DsWorker class >> configuration: aDictionary [
	"The keys: host, port and secret of the pool, name of this worker, and storage, the directory where it writes."

	^ self new
		  setConfiguration: aDictionary;
		  yourself
]

{ #category : 'logging' }
DsWorker class >> print: anException [
	"Print the exception and its stack where the output of this process goes: the log of the worker."

	| stream |
	stream := VTermOutputDriver stderr.
	(DsRemoteError describe: anException upTo: nil) allButLast do: [ :each |
			stream
				nextPutAll: each;
				lf ].
	stream flush
]

{ #category : 'starting' }
DsWorker class >> startFromArguments: aCollection [
	"Work until the pool ends. The file with the secret is read once and removed."

	| prefix file configuration |
	prefix := '--configuration='.
	file := ((aCollection detect: [ :each | each beginsWith: prefix ]) allButFirst: prefix size) asFileReference.
	configuration := file readStreamDo: [ :stream | STON fromStream: stream ].
	file ensureDelete.
	(self configuration: configuration) run
]

{ #category : 'private - tasks' }
DsWorker >> answer: aFrame [
	"Run the task and send what it answers. A task that ends its own process answers nothing, which is a failure too."

	| hasAnswered |
	hasAnswered := false.
	[
		self runTask: aFrame.
		hasAnswered := true ] ensure: [ hasAnswered ifFalse: [ self taskEndedItself: aFrame id ] ]
]

{ #category : 'private - pool' }
DsWorker >> beat [
	"Answer whether the pool still speaks."

	connection send: #beat id: (current ifNil: [ 0 ]) object: { self memorySize }.
	^ Time millisecondClockValue - lastHeard < 120000
]

{ #category : 'private - tasks' }
DsWorker >> cancel: id [
	"The blocks that the task gave to #ensure: run first. When they take too long the pool ends this image."

	| process |
	current = id ifFalse: [ ^ self ].
	process := taskProcess.
	[
		process terminate.
		self end: id with: #cancelled bytes: #[  ] ] forkAt: Processor userInterruptPriority named: 'Cancelling of a task'
]

{ #category : 'private - tasks' }
DsWorker >> causeOf: anException [

	^ (anException isKindOf: UnhandledException)
		  ifTrue: [ anException exception ]
		  ifFalse: [ anException ]
]

{ #category : 'private - pool' }
DsWorker >> connectAs: aRole [

	| result |
	result := DsConnection to: (configuration at: #host) port: (configuration at: #port) timeout: 10.
	(DsHandshake secret: (configuration at: #secret)) join: result as: aRole name: self name.
	^ result
]

{ #category : 'private - pool' }
DsWorker >> description [

	^ {
		  (#processId -> DsLibC uniqueInstance processId).
		  (#pharo -> SystemVersion current major).
		  (#memory -> self memorySize) } asDictionary
]

{ #category : 'private - tasks' }
DsWorker >> end: id with: aKind bytes: aByteArray [
	"An answer goes once: the task may have been cancelled, or failed in a process that it started."

	current = id ifFalse: [ ^ self ].
	current := nil.
	taskProcess := nil.
	[ connection send: aKind id: id bytes: aByteArray ]
		on: ConnectionClosed
		do: [ :error | "The process that reads knows it too" ]
]

{ #category : 'private - tasks' }
DsWorker >> fail: id with: anException [
	"Send what can be told of an exception. What it tells besides its text may not be sendable itself."

	| description |
	description := DsRemoteError describe: anException upTo: #runTask:.
	self end: id with: #failure bytes: ([ DsSerializer bytesOf: description ]
			 on: DsNotSendable
			 do: [ :error | DsSerializer bytesOf: (description first: 3) , { nil } ])
]

{ #category : 'private - pool' }
DsWorker >> handle: aFrame [

	aFrame kind = #task ifTrue: [ ^ self startTask: aFrame ].
	aFrame kind = #cancel ifTrue: [ ^ self cancel: aFrame id ].
	aFrame kind = #program ifTrue: [ ^ programs at: aFrame id put: aFrame ].
	aFrame kind = #forget ifTrue: [ ^ programs removeKey: aFrame id ifAbsent: [ ] ]
]

{ #category : 'accessing' }
DsWorker >> memory [
	"Answer the DsMemory of this image. It is made once: what the image held before the first task is no task's."

	^ memory ifNil: [ memory := DsMemory new ]
]

{ #category : 'accessing' }
DsWorker >> memorySize [
	"The bytes of all the memory for objects."

	^ Smalltalk vm parameterAt: 3
]

{ #category : 'accessing' }
DsWorker >> name [

	^ configuration at: #name
]

{ #category : 'operations' }
DsWorker >> newRunIn: aDirectoryName [
	"Answer a DsRun that writes in this directory of my storage."

	^ (DsRun directory: self storage / aDirectoryName memory: self memory)
		  storage: self storage fullName;
		  yourself
]

{ #category : 'private - pool' }
DsWorker >> poolIsGone [
	"The connection has ended. When nobody listens any more the image of the pool has ended without cleaning up, and I do it."

	taskProcess ifNotNil: [ taskProcess suspend ].
	self poolListens ifFalse: [ self storage ensureDeleteAll ]
]

{ #category : 'private - pool' }
DsWorker >> poolListens [

	^ [
		  (DsConnection to: (configuration at: #host) port: (configuration at: #port) timeout: 5) close.
		  true ]
		  on: NetworkError
		  do: [ :error | false ]
]

{ #category : 'private - tasks' }
DsWorker >> process: aProcess failedWith: anException [
	"A process that the task started has an error that nobody handles."

	| id process |
	id := current ifNil: [ ^ self ].
	process := taskProcess.
	self fail: id with: anException.
	process ifNotNil: [ process terminate ]
]

{ #category : 'accessing' }
DsWorker >> programAt: anInteger [
	"Answer the object that the pool sent for several tasks. It is read from its bytes when a task first asks for it."

	| program |
	program := programs at: anInteger ifAbsent: [ DsError signal: 'The worker never got what the task needs' ].
	(program isKindOf: DsFrame) ifTrue: [
			program := program object.
			programs at: anInteger put: program ].
	^ program
]

{ #category : 'private - pool' }
DsWorker >> readFrames [

	| frame |
	[
		frame := connection nextFrame.
		lastHeard := Time millisecondClockValue.
		frame kind = #quit ] whileFalse: [ self handle: frame ]
]

{ #category : 'running' }
DsWorker >> run [
	"Answer when the pool said to stop, or is gone."

	ErrorHandler default: (DsWorkerErrorHandler on: self).
	connection := (self connectAs: 'receive') sendingOn: (self connectAs: 'send').
	connection send: #ready id: 0 object: self description.
	self startBeating.
	DsSocketPoller new start.
	[ self readFrames ]
		on: ConnectionClosed
		do: [ :error | self poolIsGone ]
]

{ #category : 'private - tasks' }
DsWorker >> runTask: aFrame [

	[
		| bytes |
		bytes := DsSerializer bytesOf: (aFrame object runOn: self).
		self end: aFrame id with: #result bytes: bytes ]
		on: UnhandledException , OutOfMemory
		do: [ :unhandled | self fail: aFrame id with: (self causeOf: unhandled) ]
]

{ #category : 'initialization' }
DsWorker >> setConfiguration: aDictionary [

	configuration := aDictionary.
	programs := Dictionary new
]

{ #category : 'private - pool' }
DsWorker >> startBeating [
	"Say each second that I am there and which task runs. A pool of another machine that sends nothing for long is gone: the network may never tell."

	lastHeard := Time millisecondClockValue.
	[
		[
			[ self beat ] whileTrue: [ 1 second wait ].
			connection close ]
			on: ConnectionClosed
			do: [ :error | "The process that reads knows it too" ] ] forkAt: Processor highIOPriority named: 'Beats of a worker'
]

{ #category : 'private - tasks' }
DsWorker >> startTask: aFrame [

	current := aFrame id.
	taskProcess := [ self answer: aFrame ] newProcess.
	taskProcess
		name: 'Task of a worker';
		priority: Processor userSchedulingPriority;
		resume
]

{ #category : 'accessing' }
DsWorker >> storage [

	^ (configuration at: #storage) asFileReference
]

{ #category : 'private - tasks' }
DsWorker >> taskEndedItself: id [

	self end: id with: #failure bytes: (DsSerializer bytesOf: { 'DsError'. 'The task ended its process without an answer'.
	 ''. nil })
]
